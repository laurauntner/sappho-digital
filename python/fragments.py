import csv
import time
import requests
from pathlib import Path
from rdflib import Graph, Namespace, URIRef, Literal
from rdflib.namespace import RDF, RDFS, XSD, OWL
from typing import Optional

from inverses import add_missing_inverses

# Wikidata
SESSION = requests.Session()
SESSION.headers.update({
    "User-Agent": "SapphoDigital/1.0 (+mailto:laura.untner@fu-berlin.de)"
})
_WD_CACHE: dict[str, dict] = {}

def fetch_wikidata(qid: str) -> dict:
    if not qid:
        return {}
    if qid in _WD_CACHE:
        return _WD_CACHE[qid]
    url = f"https://www.wikidata.org/wiki/Special:EntityData/{qid}.json"
    for attempt in range(6):
        try:
            r = SESSION.get(url, timeout=30)
            if r.status_code == 200:
                entities = r.json().get("entities", {})
                data = entities.get(qid)
                # zusammengeführte Items: Wikidata liefert das Ziel-Item
                if not data and len(entities) == 1:
                    target, data = next(iter(entities.items()))
                    print(f"Wikidata-Weiterleitung: {qid} -> {target} (in der Tabelle anpassen)")
                if data:
                    _WD_CACHE[qid] = data
                    return data
            if r.status_code in (429, 500, 502, 503, 504):
                wait = r.headers.get("Retry-After", "")
                time.sleep(int(wait) if wait.isdigit() else 2 ** attempt)
                continue
            break
        except requests.RequestException:
            time.sleep(2 ** attempt)
            continue
    print(f"Wikidata nicht abrufbar: {qid}")
    return {}

def get_claim_vals(entity, prop, expect="auto"):
    vals = []
    for cl in entity.get("claims", {}).get(prop, []):
        val = cl.get("mainsnak", {}).get("datavalue", {}).get("value")
        if val is None:
            continue
        if isinstance(val, dict):
            if expect == "id":
                v = val.get("id")
                if v: vals.append(v)
            elif expect in ("url", "auto"):
                v = val.get("id") or val.get("value")
                if isinstance(v, str):
                    vals.append(v)
            else:
                v = val.get("id") or val.get("value")
                if v: vals.append(str(v))
        else:
            vals.append(str(val))
    return vals

def normalize_dbpedia_url(url: Optional[str]) -> Optional[str]:
    if not url:
        return None
    u = url.strip()
    if u.startswith("http://"):
        u = "https://" + u[len("http://"):]
    u = u.replace("://dbpedia.org/page/", "://dbpedia.org/resource/")
    return u if u.startswith("https://dbpedia.org/") else None

def dbpedia_from_sitelinks(entity: dict) -> Optional[str]:
    sl = entity.get("sitelinks", {}) or {}
    title = None
    if "enwiki" in sl:
        title = sl["enwiki"].get("title")
    elif "dewiki" in sl:
        title = sl["dewiki"].get("title")
    else:
        for k, v in sl.items():
            if k.endswith("wiki") and isinstance(v, dict) and v.get("title"):
                title = v["title"]
                break
    if not title:
        return None
    return f"https://dbpedia.org/resource/{title.replace(' ', '_')}"

# -----------------------------------------------------------------------
# Pfade
# -----------------------------------------------------------------------
INPUT_FILE = "../data/sappho_fragments_qids.csv"
OUTPUT_FILE = "../data/rdf/fragments.ttl"

# -----------------------------------------------------------------------
# Namespaces
# -----------------------------------------------------------------------
SD = Namespace("https://sappho-digital.com/")
ECRM = Namespace("http://erlangen-crm.org/current/")
LRMOO = Namespace("http://iflastandards.info/ns/lrm/lrmoo/")
WD = "http://www.wikidata.org/entity/"

# -----------------------------------------------------------------------
# Graph
# -----------------------------------------------------------------------
g = Graph()
g.bind("", SD)
g.bind("ecrm", ECRM)
g.bind("lrmoo", LRMOO)
g.bind("rdfs", RDFS)
g.bind("xsd", XSD)
g.bind("owl", OWL)

# -----------------------------------------------------------------------
# Hilfsfunktion
# -----------------------------------------------------------------------

def add_bilingual(g: Graph, uri: URIRef, label_de: str, label_en: str) -> None:
    """Fügt rdfs:label in beiden Sprachen hinzu."""
    g.add((uri, RDFS.label, Literal(label_de, lang="de")))
    g.add((uri, RDFS.label, Literal(label_en, lang="en")))


# -----------------------------------------------------------------------
# Einmalige Knoten / Typen
# -----------------------------------------------------------------------

# ID-Typen
g.add((SD["id_type/sappho-digital"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["id_type/sappho-digital"], "Sappho-Digital-ID", "Sappho Digital ID")

g.add((SD["id_type/wikidata"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["id_type/wikidata"], "Wikidata-ID", "Wikidata ID")

g.add((SD["id_type/dbpedia"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["id_type/dbpedia"], "DBpedia-ID", "DBpedia ID")

g.add((SD["id_type/goodreads"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["id_type/goodreads"], "Goodreads-Werk-ID", "Goodreads Work ID")

# Geschlechtstypen (dieselben IRIs wie in authors.py)
g.add((SD["gender/Q6581072"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["gender/Q6581072"], "weiblich", "female")
g.add((SD["gender/Q6581072"], OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q6581072")))

g.add((SD["gender/Q6581097"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["gender/Q6581097"], "männlich", "male")
g.add((SD["gender/Q6581097"], OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q6581097")))

g.add((SD["gender_type/wikidata"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["gender_type/wikidata"], "Wikidata-Geschlecht", "Wikidata Gender")
g.add((SD["gender_type/wikidata"], ECRM.P2i_is_type_of, SD["gender/Q6581072"]))
g.add((SD["gender_type/wikidata"], ECRM.P2i_is_type_of, SD["gender/Q6581097"]))
g.add((SD["gender/Q6581072"], ECRM.P2_has_type, SD["gender_type/wikidata"]))
g.add((SD["gender/Q6581097"],   ECRM.P2_has_type, SD["gender_type/wikidata"]))

# Gattung (dieselbe IRI wie in works.py)
g.add((SD["genre_type/sappho-digital"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["genre_type/sappho-digital"], "Sappho-Digital-Gattung", "Sappho Digital Genre")

g.add((SD["genre/Lyrik"], RDF.type, ECRM.E55_Type))
add_bilingual(g, SD["genre/Lyrik"], "Lyrik", "Lyric Poetry")
g.add((SD["genre/Lyrik"], ECRM.P2_has_type, SD["genre_type/sappho-digital"]))
# P2i_is_type_of setzt works.py (sonst überschreibt merge.py die Liste)

# Autorin Sappho
g.add((SD["person/author_sappho"], RDF.type, ECRM.E21_Person))
g.add((SD["person/author_sappho"], RDFS.label, Literal("Sappho", lang="de")))
g.add((SD["person/author_sappho"], ECRM.P1_is_identified_by, SD["identifier/Q17892"]))
g.add((SD["person/author_sappho"], ECRM.P1_is_identified_by, SD["identifier/author_sappho"]))
g.add((SD["person/author_sappho"], ECRM.P2_has_type, SD["gender/Q6581072"]))
g.add((SD["person/author_sappho"], OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q17892")))

# Identifiers Sappho
g.add((SD["identifier/author_sappho"], RDF.type, ECRM.E42_Identifier))
g.add((SD["identifier/author_sappho"], RDFS.label, Literal("author_sappho")))
g.add((SD["identifier/author_sappho"], ECRM.P1i_identifies, SD["person/author_sappho"]))
g.add((SD["identifier/author_sappho"], ECRM.P2_has_type, SD["id_type/sappho-digital"]))
g.add((SD["id_type/sappho-digital"], ECRM.P2i_is_type_of, SD["identifier/author_sappho"]))

g.add((SD["identifier/Q17892"], RDF.type, ECRM.E42_Identifier))
g.add((SD["identifier/Q17892"], RDFS.label, Literal("Q17892")))
g.add((SD["identifier/Q17892"], ECRM.P1i_identifies, SD["person/author_sappho"]))
g.add((SD["identifier/Q17892"], ECRM.P2_has_type, SD["id_type/wikidata"]))
g.add((SD["id_type/wikidata"], ECRM.P2i_is_type_of, SD["identifier/Q17892"]))

# Editor Bagordo
g.add((SD["person/editor_bagordo"], RDF.type, ECRM.E21_Person))
g.add((SD["person/editor_bagordo"], RDFS.label, Literal("Andreas Bagordo", lang="de")))
g.add((SD["person/editor_bagordo"], ECRM.P1_is_identified_by, SD["identifier/Q495907"]))
g.add((SD["person/editor_bagordo"], ECRM.P1_is_identified_by, SD["identifier/editor_bagordo"]))
g.add((SD["person/editor_bagordo"], ECRM.P2_has_type, SD["gender/Q6581097"]))
g.add((SD["person/editor_bagordo"], OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q495907")))

g.add((SD["identifier/editor_bagordo"], RDF.type, ECRM.E42_Identifier))
g.add((SD["identifier/editor_bagordo"], RDFS.label, Literal("editor_bagordo")))
g.add((SD["identifier/editor_bagordo"], ECRM.P1i_identifies, SD["person/editor_bagordo"]))
g.add((SD["identifier/editor_bagordo"], ECRM.P2_has_type, SD["id_type/sappho-digital"]))
g.add((SD["id_type/sappho-digital"], ECRM.P2i_is_type_of, SD["identifier/editor_bagordo"]))

g.add((SD["identifier/Q495907"], RDF.type, ECRM.E42_Identifier))
g.add((SD["identifier/Q495907"], RDFS.label, Literal("Q495907")))
g.add((SD["identifier/Q495907"], ECRM.P1i_identifies, SD["person/editor_bagordo"]))
g.add((SD["identifier/Q495907"], ECRM.P2_has_type, SD["id_type/wikidata"]))
g.add((SD["id_type/wikidata"], ECRM.P2i_is_type_of, SD["identifier/Q495907"]))

def add_sd_identifier(target: URIRef, id_key: str) -> None:
    """Lokale Sappho-Digital-ID (E42) für eine Ressource."""
    id_uri = SD[f"identifier/{id_key}"]
    g.add((target, ECRM.P1_is_identified_by, id_uri))
    g.add((id_uri, RDF.type, ECRM.E42_Identifier))
    g.add((id_uri, RDFS.label, Literal(id_key)))
    g.add((id_uri, ECRM.P1i_identifies, target))
    g.add((id_uri, ECRM.P2_has_type, SD["id_type/sappho-digital"]))

# Gesamtwerk Sappho
g.add((SD["work/sappho-work"], RDF.type, LRMOO.F1_Work))
add_sd_identifier(SD["work/sappho-work"], "work_sappho-work")
add_bilingual(g, SD["work/sappho-work"], "Sapphos Werk", "Sappho's Work")
g.add((SD["work/sappho-work"], LRMOO.R16i_was_created_by, SD["work_creation/sappho-work"]))

g.add((SD["work_creation/sappho-work"], RDF.type, LRMOO.F27_Work_Creation))
add_bilingual(g, SD["work_creation/sappho-work"],
              "Entstehung von Sapphos Werk", "Creation of Sappho's Work")
g.add((SD["work_creation/sappho-work"], ECRM.P14_carried_out_by, SD["person/author_sappho"]))
g.add((SD["work_creation/sappho-work"], LRMOO.R16_created, SD["work/sappho-work"]))

# -----------------------------------------------------------------------
# Andreas Bagordos Ausgabe
# -----------------------------------------------------------------------
manifestation_uri         = SD["manifestation/sappho_bagordo"]
manifestation_creation_uri = SD["manifestation_creation/sappho_bagordo"]
title_uri                 = SD["title/manifestation/sappho_bagordo"]
pub_place_uri             = SD["place/place_42b32e43"]
publisher_uri             = SD["publisher/publisher_patmos"]
time_span_uri             = SD["timespan/2009"]

g.add((manifestation_uri, RDF.type, LRMOO.F3_Manifestation))
add_bilingual(g, manifestation_uri,
              "Andreas Bagordos Sappho-Ausgabe",
              "Andreas Bagordo’s Sappho edition")
g.add((manifestation_uri, LRMOO.R24i_was_created_through, manifestation_creation_uri))
g.add((manifestation_uri, ECRM.P102_has_title, title_uri))
g.add((manifestation_uri, ECRM.P1_is_identified_by, SD["identifier/Q141262334"]))
g.add((manifestation_uri, OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q141262334")))

g.add((SD["identifier/Q141262334"], RDF.type, ECRM.E42_Identifier))
g.add((SD["identifier/Q141262334"], RDFS.label, Literal("Q141262334")))
g.add((SD["identifier/Q141262334"], ECRM.P1i_identifies, manifestation_uri))
g.add((SD["identifier/Q141262334"], ECRM.P2_has_type, SD["id_type/wikidata"]))
g.add((SD["id_type/wikidata"], ECRM.P2i_is_type_of, SD["identifier/Q141262334"]))

# Lokale Sappho-Digital-ID der Edition
add_sd_identifier(manifestation_uri, "manifestation_sappho_bagordo")
add_sd_identifier(publisher_uri, "publisher_patmos")
add_sd_identifier(pub_place_uri, "place_42b32e43")

g.add((manifestation_creation_uri, RDF.type, LRMOO.F30_Manifestation_Creation))
add_bilingual(g, manifestation_creation_uri,
              "Entstehung von Andreas Bagordos Sappho-Ausgabe",
              "Manifestation Creation of Andreas Bagordo’s Sappho edition")
g.add((manifestation_creation_uri, LRMOO.R24_created, manifestation_uri))
g.add((manifestation_creation_uri, ECRM.P14_carried_out_by, SD["person/editor_bagordo"]))
g.add((manifestation_creation_uri, ECRM.P14_carried_out_by, publisher_uri))
g.add((manifestation_creation_uri, ECRM["P4_has_time-span"], time_span_uri))
g.add((manifestation_creation_uri, ECRM.P7_took_place_at, pub_place_uri))

# Titel
g.add((title_uri, RDF.type, ECRM.E35_Title))
g.add((title_uri, RDFS.label, Literal("Sappho. Gedichte. Griechisch-Deutsch", lang="de")))
g.add((title_uri, ECRM.P102i_is_title_of, manifestation_uri))

# Verlag
g.add((publisher_uri, RDF.type, ECRM.E74_Group))
g.add((publisher_uri, RDFS.label, Literal("Patmos", lang="de")))
g.add((publisher_uri, ECRM.P14i_performed, manifestation_creation_uri))
g.add((publisher_uri, OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q1463096")))

# Erscheinungsort
g.add((pub_place_uri, RDF.type, ECRM.E53_Place))
g.add((pub_place_uri, RDFS.label, Literal("Düsseldorf", lang="de")))
g.add((pub_place_uri, ECRM.P7i_witnessed, manifestation_creation_uri))
g.add((pub_place_uri, OWL.sameAs, URIRef("http://www.wikidata.org/entity/Q1718")))

# Zeitspanne
g.add((time_span_uri, RDF.type, ECRM["E52_Time-Span"]))
g.add((time_span_uri, RDFS.label, Literal("2009", datatype=XSD.gYear)))
g.add((time_span_uri, ECRM["P4i_is_time-span_of"], manifestation_creation_uri))

# -----------------------------------------------------------------------
# Fragmente einlesen
# -----------------------------------------------------------------------
all_expressions = []
all_fragments = []

with open(INPUT_FILE, newline='', encoding="utf-8") as f:
    reader = csv.DictReader(f, delimiter=';')
    for row in reader:
        qid_url = row["Wikidata Link"]
        label   = row["Wikidata Label"]
        db_id   = row["Database"]

        if "21351,1–8" in label:
            frag_id  = "bibl_sappho_21351_1-8"
            frag_num = "21351,1–8"
        elif "21351+21376r" in label:
            frag_id  = "bibl_sappho_21351_9-12_21376r_1-8"
            frag_num = "21351,9–12+21376r,1–8"
        else:
            frag_num = db_id
            frag_id  = f"bibl_sappho_{frag_num}"

        frag_uri          = SD[f"fragment/{frag_id}"]
        expr_uri          = SD[f"expression/{frag_id}"]
        expr_creation_uri = SD[f"expression_creation/{frag_id}"]
        title_frag_uri    = SD[f"title/expression/{frag_id}"]

        all_expressions.append(expr_uri)
        all_fragments.append(frag_uri)

        # Fragment als Werk (F1): Mitglied von Sapphos Gesamtwerk (R10), realisiert in der Expression (R3)
        g.add((frag_uri, RDF.type, LRMOO.F1_Work))
        add_sd_identifier(frag_uri, f"work_{frag_id}")
        add_bilingual(g, frag_uri,
                      f"Fragment {frag_num} Voigt",
                      f"Fragment {frag_num} Voigt")
        g.add((frag_uri, LRMOO.R3_is_realised_in, expr_uri))
        g.add((frag_uri, LRMOO.R10_is_member_of, SD["work/sappho-work"]))

        # Expression Creation
        g.add((expr_creation_uri, RDF.type, LRMOO.F28_Expression_Creation))
        add_bilingual(g, expr_creation_uri,
                      f"Expressionserstellung von Fragment {frag_num} Voigt",
                      f"Expression Creation of Fragment {frag_num} Voigt")
        g.add((expr_creation_uri, ECRM.P14_carried_out_by, SD["person/editor_bagordo"]))
        g.add((expr_creation_uri, LRMOO.R17_created, expr_uri))

        # Expression (F2)
        g.add((expr_uri, RDF.type, LRMOO.F2_Expression))
        add_bilingual(g, expr_uri,
                      f"Expression von Fragment {frag_num} Voigt",
                      f"Expression of Fragment {frag_num} Voigt")
        g.add((expr_uri, LRMOO.R17i_was_created_by, expr_creation_uri))
        g.add((expr_uri, ECRM.P102_has_title, title_frag_uri))
        g.add((expr_uri, ECRM.P2_has_type, SD["genre/Lyrik"]))
        g.add((expr_uri, LRMOO.R3i_realises, frag_uri))
        g.add((expr_uri, LRMOO.R4i_is_embodied_in, SD["manifestation/sappho_bagordo"]))
        g.add((expr_uri, OWL.sameAs, URIRef(qid_url)))

        # Titel
        g.add((title_frag_uri, RDF.type, ECRM.E35_Title))
        g.add((title_frag_uri, RDFS.label, Literal(f"Fragment {frag_num} Voigt", lang="de")))
        g.add((title_frag_uri, RDFS.label, Literal(f"Fragment {frag_num} Voigt", lang="en")))
        g.add((title_frag_uri, ECRM.P102i_is_title_of, expr_uri))

        # Wikidata-Identifier
        qid = qid_url.split("/")[-1]
        g.add((SD[f"identifier/{qid}"], RDF.type, ECRM.E42_Identifier))
        g.add((SD[f"identifier/{qid}"], RDFS.label, Literal(qid)))
        g.add((SD[f"identifier/{qid}"], ECRM.P1i_identifies, expr_uri))
        g.add((SD[f"identifier/{qid}"], ECRM.P2_has_type, SD["id_type/wikidata"]))
        g.add((SD["id_type/wikidata"], ECRM.P2i_is_type_of, SD[f"identifier/{qid}"]))

        # Sappho-Digital-Identifier
        g.add((SD[f"identifier/{frag_id}"], RDF.type, ECRM.E42_Identifier))
        g.add((SD[f"identifier/{frag_id}"], RDFS.label, Literal(frag_id)))
        g.add((SD[f"identifier/{frag_id}"], ECRM.P1i_identifies, expr_uri))
        g.add((SD[f"identifier/{frag_id}"], ECRM.P2_has_type, SD["id_type/sappho-digital"]))
        g.add((SD["id_type/sappho-digital"], ECRM.P2i_is_type_of, SD[f"identifier/{frag_id}"]))

        entity = fetch_wikidata(qid)

        # DBpedia
        dbpedia_links = set()
        for p in ("P2888", "P1709"):
            for raw in get_claim_vals(entity, p, expect="url"):
                norm = normalize_dbpedia_url(raw)
                if norm:
                    dbpedia_links.add(norm)
        if not dbpedia_links:
            maybe = normalize_dbpedia_url(dbpedia_from_sitelinks(entity))
            if maybe:
                dbpedia_links.add(maybe)

        for link in dbpedia_links:
            db_key   = link.rsplit("/", 1)[-1] or "resource"
            db_id_uri = SD[f"identifier/{db_key}"]
            g.add((expr_uri, ECRM.P1_is_identified_by, db_id_uri))
            g.add((db_id_uri, RDF.type, ECRM.E42_Identifier))
            g.add((db_id_uri, RDFS.label, Literal(db_key)))
            g.add((db_id_uri, ECRM.P1i_identifies, expr_uri))
            g.add((db_id_uri, ECRM.P2_has_type, SD["id_type/dbpedia"]))
            g.add((expr_uri, OWL.sameAs, URIRef(link)))

        # Goodreads Work (P8383)
        for gr in set(get_claim_vals(entity, "P8383", expect="str")):
            gr = (gr or "").strip()
            if not gr:
                continue
            gr_uri = SD[f"identifier/{gr}"]
            g.add((expr_uri, ECRM.P1_is_identified_by, gr_uri))
            g.add((gr_uri, RDF.type, ECRM.E42_Identifier))
            g.add((gr_uri, RDFS.label, Literal(gr)))
            g.add((gr_uri, ECRM.P1i_identifies, expr_uri))
            g.add((gr_uri, ECRM.P2_has_type, SD["id_type/goodreads"]))
            g.add((expr_uri, OWL.sameAs, URIRef(f"https://www.goodreads.com/work/show/{gr}")))

# Werk–Fragment-Zuordnung
work_uri = SD["work/sappho-work"]
for frag_uri in all_fragments:
    g.add((work_uri, LRMOO.R10i_has_member, frag_uri))

# Sammel-Embodiment
g.add((manifestation_uri, RDF.type, LRMOO.F3_Manifestation))
for expr_uri in all_expressions:
    g.add((manifestation_uri, LRMOO.R4_embodies, expr_uri))

# -----------------------------------------------------------------------
# Speichern
# -----------------------------------------------------------------------
print(f"Inverse ergänzt: {add_missing_inverses(g)}")
Path(OUTPUT_FILE).parent.mkdir(parents=True, exist_ok=True)
g.serialize(destination=OUTPUT_FILE, format="turtle")

xml_output = OUTPUT_FILE.replace(".ttl", ".rdf")
g.serialize(destination=xml_output, format="pretty-xml")

jsonld_output = OUTPUT_FILE.replace(".ttl", ".jsonld")
g.serialize(destination=jsonld_output, format="json-ld")