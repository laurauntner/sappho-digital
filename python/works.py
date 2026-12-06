import requests
import time
from lxml import etree
from rdflib import Graph, Namespace, URIRef, Literal
from rdflib.namespace import RDF, RDFS, XSD, OWL
from pathlib import Path
from typing import Optional
from collections import defaultdict

from person_names import preferred_person_names, add_person_names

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

def get_p625_coords_as_string(entity: dict) -> list[str]:
    coords = []
    for cl in entity.get("claims", {}).get("P625", []):
        val = cl.get("mainsnak", {}).get("datavalue", {}).get("value")
        if not isinstance(val, dict):
            continue
        lat = val.get("latitude")
        lon = val.get("longitude")
        if lat is None or lon is None:
            continue
        coords.append(f"{lat}, {lon}")
    return coords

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
INPUT_FILE  = "../data/lists/sappho-rez_alle.xml"
OUTPUT_FILE = "../data/rdf/works.ttl"

# -----------------------------------------------------------------------
# Namespaces
# -----------------------------------------------------------------------
NSMAP  = {"tei": "http://www.tei-c.org/ns/1.0"}
SD     = Namespace("https://sappho-digital.com/")
ECRM   = Namespace("http://erlangen-crm.org/current/")
LRMOO  = Namespace("http://iflastandards.info/ns/lrm/lrmoo/")
WD     = "http://www.wikidata.org/entity/"
WDCOM  = "http://commons.wikimedia.org/wiki/Special:FilePath/"
XML_NS = "{http://www.w3.org/XML/1998/namespace}"

# -----------------------------------------------------------------------
# Graph
# -----------------------------------------------------------------------
g = Graph()
g.bind(":", SD)
g.bind("ecrm", ECRM)
g.bind("lrmoo", LRMOO)
g.bind("rdfs", RDFS)
g.bind("xsd", XSD)
g.bind("owl", OWL)

# -----------------------------------------------------------------------
# Hilfsfunktionen
# -----------------------------------------------------------------------

def add_bilingual(g: Graph, uri: URIRef, label_de: str, label_en: str) -> None:
    """Fügt rdfs:label in beiden Sprachen hinzu."""
    g.add((uri, RDFS.label, Literal(label_de, lang="de")))
    g.add((uri, RDFS.label, Literal(label_en, lang="en")))


# Identifier-Typen
_IDTYPE_LABELS: dict[str, tuple[str, str]] = {
    "wikidata":  ("Wikidata-ID",         "Wikidata ID"),
    "dbpedia":   ("DBpedia-ID",          "DBpedia ID"),
    "gnd":       ("GND-ID",              "GND ID"),
    "viaf":      ("VIAF-ID",             "VIAF ID"),
    "goodreads": ("Goodreads-Werk-ID",   "Goodreads Work ID"),
    "sappho-digital": ("Sappho-Digital-ID", "Sappho Digital ID"),
}

def ensure_id_type(type_local: str) -> URIRef:
    """Legt E55_Type für einen Identifier-Typ an (einmalig, zweisprachig)."""
    type_uri = SD[f"id_type/{type_local}"]
    if (type_uri, RDF.type, ECRM.E55_Type) not in g:
        g.add((type_uri, RDF.type, ECRM.E55_Type))
        label_de, label_en = _IDTYPE_LABELS[type_local]
        add_bilingual(g, type_uri, label_de, label_en)
    return type_uri

# Gattungstyp
def ensure_genre_type() -> URIRef:
    gt_uri = SD["genre_type/sappho-digital"]
    if (gt_uri, RDF.type, ECRM.E55_Type) not in g:
        g.add((gt_uri, RDF.type, ECRM.E55_Type))
        add_bilingual(g, gt_uri, "Sappho-Digital-Gattung", "Sappho Digital Genre")
    return gt_uri

# Identifier-Typ-URIs vorab anlegen
idtype_wikidata = ensure_id_type("wikidata")
idtype_dbpedia  = ensure_id_type("dbpedia")
idtype_gnd      = ensure_id_type("gnd")
idtype_viaf     = ensure_id_type("viaf")
idtype_gr       = ensure_id_type("goodreads")
ensure_id_type("sappho-digital")

genre_type_uri = ensure_genre_type()

# Zeitspannen
def add_timespan(date_el, event_uri: URIRef) -> None:
    """Hängt eine E52_Time-Span an ein Ereignis (F28/F30).

    - @when            → timespan/{jahr}, Label "1795"^^xsd:gYear (wie bisher)
    - @notBefore/@notAfter → timespan/{von}-{bis}, Label "1554–1557"
    - nur @notAfter (»n. n.«) → timespan/nn{jahr}, Label "1791 (n. n.)"
    Ungefähre Daten erhalten zusätzlich P82a/P82b (xsd:dateTime, da HermiT
    xsd:gYear in Datenproperties nicht unterstützt). Das Label beginnt immer
    mit dem frühesten bekannten Jahr, damit die Kompetenzfragen es per
    SUBSTR auslesen können.
    """
    if date_el is None:
        return
    when       = date_el.get("when")
    not_before = date_el.get("notBefore")
    not_after  = date_el.get("notAfter")

    if when:
        ts_uri = SD[f"timespan/{when}"]
        label  = Literal(when, datatype=XSD.gYear)
    elif not_before and not_after:
        ts_uri = SD[f"timespan/{not_before}-{not_after}"]
        label  = Literal(f"{not_before}–{not_after}")
    elif not_after:
        ts_uri = SD[f"timespan/nn{not_after}"]
        label  = Literal(f"{not_after} (n. n.)")
    else:
        return

    g.add((ts_uri, RDF.type, ECRM["E52_Time-Span"]))
    g.add((ts_uri, RDFS.label, label))
    if not when:
        if not_before:
            g.add((ts_uri, ECRM.P82a_begin_of_the_begin,
                   Literal(f"{not_before[:4]}-01-01T00:00:00", datatype=XSD.dateTime)))
        g.add((ts_uri, ECRM.P82b_end_of_the_end,
               Literal(f"{not_after[:4]}-12-31T23:59:59", datatype=XSD.dateTime)))
    g.add((ts_uri, ECRM["P4i_is_time-span_of"], event_uri))
    g.add((event_uri, ECRM["P4_has_time-span"], ts_uri))

# -----------------------------------------------------------------------
# XML parsen
# -----------------------------------------------------------------------
tree     = etree.parse(INPUT_FILE)
root     = tree.getroot()
all_bibls  = root.findall(".//tei:bibl", namespaces=NSMAP)
top_bibls  = [b for b in all_bibls if b.getparent().tag != f"{{{NSMAP['tei']}}}bibl"]

# Gleiche Hauptwerk-ID mit unterschiedlichen Publikationsjahren (gleichlautende
# Sammelbände, Zeitschriften über mehrere Jahrgänge): je Jahr eine eigene Manifestation
_manif_years = defaultdict(set)
for _b in top_bibls:
    _dp = _b.find("tei:date[@type='published']", namespaces=NSMAP)
    _nb = _b.find("tei:bibl", namespaces=NSMAP)
    if _dp is None or _nb is None:
        continue
    _nid = _nb.get("key") or _b.get(f"{XML_NS}id")
    _manif_years[_nid].add(_dp.get("when"))
SPLIT_MANIF = {k for k, v in _manif_years.items() if len(v) > 1}

# Erscheinungsorte: eine URI je Wikidata-Entität (der erste @key gewinnt;
# dieselbe Regel nutzt authors.py für Geburts- und Sterbeorte)
def _norm_wd(ref: str) -> str:
    ref = (ref or "").strip()
    return "https://" + ref[len("http://"):] if ref.startswith("http://www.wikidata.org/") else ref

PLACE_BY_QID: dict = {}
for _pp in root.findall(".//tei:pubPlace", namespaces=NSMAP):
    _ref, _pid = _norm_wd(_pp.get("ref")), _pp.get("key")
    if _ref.startswith("https://www.wikidata.org/entity/") and _pid:
        PLACE_BY_QID.setdefault(_ref, _pid)


def add_sd_identifier(target: URIRef, id_key: str) -> None:
    """Lokale Sappho-Digital-ID (E42) für eine Ressource."""
    id_uri = SD[f"identifier/{id_key}"]
    g.add((target, ECRM.P1_is_identified_by, id_uri))
    g.add((id_uri, RDF.type, ECRM.E42_Identifier))
    g.add((id_uri, RDFS.label, Literal(id_key)))
    g.add((id_uri, ECRM.P1i_identifies, target))
    g.add((id_uri, ECRM.P2_has_type, SD["id_type/sappho-digital"]))

PREFERRED_NAMES = preferred_person_names(top_bibls)

# -----------------------------------------------------------------------
# Hauptschleife
# -----------------------------------------------------------------------
for bibl in top_bibls:
    bibl_id = bibl.get(f"{XML_NS}id")
    if not bibl_id:
        continue

    bibl_uri          = SD[f"expression/{bibl_id}"]
    creation_expr_uri = SD[f"expression_creation/{bibl_id}"]

    title_el     = bibl.find("tei:title[@type='text']", namespaces=NSMAP)
    title_string = title_el.text.strip() if title_el is not None and title_el.text else None

    # Expression
    g.add((bibl_uri, RDF.type, LRMOO.F2_Expression))
    g.add((bibl_uri, RDFS.label, Literal(title_string or "[??]", lang="de")))

    if title_string:
        title_uri = SD[f"title/expression/{bibl_id}"]
        g.add((bibl_uri, ECRM.P102_has_title, title_uri))
        g.add((title_uri, RDF.type, ECRM.E35_Title))
        g.add((title_uri, RDFS.label, Literal(title_string, lang="de")))
        g.add((title_uri, ECRM.P102i_is_title_of, bibl_uri))

    g.add((bibl_uri, LRMOO.R17i_was_created_by, creation_expr_uri))

    # Expression Creation
    expr_label = title_string if title_string else "[??]"
    g.add((creation_expr_uri, RDF.type, LRMOO.F28_Expression_Creation))
    add_bilingual(g, creation_expr_uri,
                  f"Expressionserstellung von {expr_label}",
                  f"Expression Creation of {expr_label}")
    g.add((creation_expr_uri, LRMOO.R17_created, bibl_uri))

    # Lokale Sappho-Digital-ID
    sd_id_uri = SD[f"identifier/{bibl_id}"]
    g.add((bibl_uri, ECRM.P1_is_identified_by, sd_id_uri))
    g.add((sd_id_uri, RDF.type, ECRM.E42_Identifier))
    g.add((sd_id_uri, RDFS.label, Literal(bibl_id)))
    g.add((sd_id_uri, ECRM.P1i_identifies, bibl_uri))
    g.add((sd_id_uri, ECRM.P2_has_type, SD["id_type/sappho-digital"]))

    # Wikidata-Referenzen: äußeres bibl -> immer F2, inneres bibl -> immer F3
    outer_ref = bibl.get("ref") or ""
    _nested_bibl = bibl.find("tei:bibl", namespaces=NSMAP)
    inner_ref = (_nested_bibl.get("ref") or "") if _nested_bibl is not None else ""

    outer_is_wd = "wikidata.org/entity/" in outer_ref
    inner_is_wd = "wikidata.org/entity/" in inner_ref

    entity = {}

    def _add_wd_identifiers(target: URIRef, qid: str) -> None:
        wd_id_uri = SD[f"identifier/{qid}"]
        g.add((target, ECRM.P1_is_identified_by, wd_id_uri))
        g.add((wd_id_uri, RDF.type, ECRM.E42_Identifier))
        g.add((wd_id_uri, RDFS.label, Literal(qid)))
        g.add((wd_id_uri, ECRM.P1i_identifies, target))
        g.add((wd_id_uri, ECRM.P2_has_type, idtype_wikidata))

    if outer_is_wd:
        outer_qid = outer_ref.split("/")[-1]
        g.add((bibl_uri, OWL.sameAs, URIRef(outer_ref)))
        _add_wd_identifiers(bibl_uri, outer_qid)
        entity = fetch_wikidata(outer_qid)

    if inner_is_wd and not outer_is_wd:
        inner_qid = inner_ref.split("/")[-1]
        entity = fetch_wikidata(inner_qid)

    if outer_is_wd and entity:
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
            db_key    = link.rsplit("/", 1)[-1] or "resource"
            db_id_uri = SD[f"identifier/{db_key}"]
            g.add((bibl_uri, ECRM.P1_is_identified_by, db_id_uri))
            g.add((db_id_uri, RDF.type, ECRM.E42_Identifier))
            g.add((db_id_uri, RDFS.label, Literal(db_key)))
            g.add((db_id_uri, ECRM.P1i_identifies, bibl_uri))
            g.add((db_id_uri, ECRM.P2_has_type, idtype_dbpedia))
            g.add((bibl_uri, OWL.sameAs, URIRef(link)))

        # GND
        for gnd in set(get_claim_vals(entity, "P227", expect="str")):
            gnd = (gnd or "").strip().replace(" ", "")
            if not gnd:
                continue
            gnd_uri = SD[f"identifier/{gnd}"]
            g.add((bibl_uri, ECRM.P1_is_identified_by, gnd_uri))
            g.add((gnd_uri, RDF.type, ECRM.E42_Identifier))
            g.add((gnd_uri, RDFS.label, Literal(gnd)))
            g.add((gnd_uri, ECRM.P1i_identifies, bibl_uri))
            g.add((gnd_uri, ECRM.P2_has_type, idtype_gnd))
            g.add((bibl_uri, OWL.sameAs, URIRef(f"https://d-nb.info/gnd/{gnd}")))

        # VIAF
        for viaf in set(get_claim_vals(entity, "P214", expect="str")):
            viaf = (viaf or "").strip().replace(" ", "")
            if not viaf:
                continue
            viaf_uri = SD[f"identifier/{viaf}"]
            g.add((bibl_uri, ECRM.P1_is_identified_by, viaf_uri))
            g.add((viaf_uri, RDF.type, ECRM.E42_Identifier))
            g.add((viaf_uri, RDFS.label, Literal(viaf)))
            g.add((viaf_uri, ECRM.P1i_identifies, bibl_uri))
            g.add((viaf_uri, ECRM.P2_has_type, idtype_viaf))
            g.add((bibl_uri, OWL.sameAs, URIRef(f"https://viaf.org/viaf/{viaf}")))

        # Goodreads
        for gr in set(get_claim_vals(entity, "P8383", expect="str")):
            gr = (gr or "").strip()
            if not gr:
                continue
            gr_uri = SD[f"identifier/{gr}"]
            g.add((bibl_uri, ECRM.P1_is_identified_by, gr_uri))
            g.add((gr_uri, RDF.type, ECRM.E42_Identifier))
            g.add((gr_uri, RDFS.label, Literal(gr)))
            g.add((gr_uri, ECRM.P1i_identifies, bibl_uri))
            g.add((gr_uri, ECRM.P2_has_type, idtype_gr))
            g.add((bibl_uri, OWL.sameAs, URIRef(f"https://www.goodreads.com/work/show/{gr}")))

        # Wikimedia-Bild
        img = next((v for v in get_claim_vals(entity, "P18", expect="auto") if v), None)
        if img:
            img_url = WDCOM + img.replace(" ", "_")
            g.add((bibl_uri, RDFS.seeAlso, URIRef(img_url)))

    # Digitale Kopie
    ref_el = bibl.find("tei:ref", namespaces=NSMAP)
    if ref_el is not None and ref_el.text:
        url          = ref_el.text.strip()
        digital_uri  = SD[f"digital/{bibl_id}"]
        digital_label = title_string or "[??]"
        g.add((digital_uri, RDF.type, ECRM.E73_Information_Object))
        add_bilingual(g, digital_uri,
                      f"Digitale Kopie von {digital_label}",
                      f"Digital Copy of {digital_label}")
        # P130 (shows features of) generalisiert in CIDOC CRM "copy of"; P138 verlangt ein E36_Visual_Item
        g.add((digital_uri, ECRM.P130_shows_features_of, bibl_uri))
        g.add((digital_uri, RDFS.seeAlso, URIRef(url)))
        g.add((bibl_uri, ECRM.P130i_features_are_also_found_on, digital_uri))

    # Daten
    date_created   = bibl.find("tei:date[@type='created']",   namespaces=NSMAP)
    date_published = bibl.find("tei:date[@type='published']", namespaces=NSMAP)

    add_timespan(date_created, creation_expr_uri)

    # Manifestation
    if date_published is not None:
        nested_bibl = bibl.find("tei:bibl", namespaces=NSMAP)
        if nested_bibl is not None:
            nested_id      = nested_bibl.get("key") or bibl_id
            work_title_el  = nested_bibl.find("tei:title[@type='work']", namespaces=NSMAP)
            work_title     = work_title_el.text.strip() if work_title_el is not None and work_title_el.text else None
        else:
            nested_id  = bibl_id
            work_title = title_string

        final_label = work_title or title_string or "[??]"

        manif_id = nested_id
        if nested_id in SPLIT_MANIF:
            manif_id = f"{nested_id}_{date_published.get('when') or bibl_id}"
        # Normdaten des übergeordneten Titels (z. B. einer Zeitschrift) gelten
        # nicht für die einzelne Ausgabe: dann rdfs:seeAlso statt owl:sameAs
        manif_link = RDFS.seeAlso if nested_id in SPLIT_MANIF else OWL.sameAs
        # ... und auch keine Identifikatoren der einzelnen Ausgabe
        manif_own_ids = nested_id not in SPLIT_MANIF

        manifestation_uri  = SD[f"manifestation/{manif_id}"]
        creation_manif_uri = SD[f"manifestation_creation/{manif_id}"]

        g.add((manifestation_uri, RDF.type, LRMOO.F3_Manifestation))
        g.add((manifestation_uri, RDFS.label, Literal(final_label, lang="de")))
        if work_title or title_string:
            manif_title_uri = SD[f"title/manifestation/{manif_id}"]
            g.add((manifestation_uri, ECRM.P102_has_title, manif_title_uri))
            g.add((manif_title_uri, RDF.type, ECRM.E35_Title))
            g.add((manif_title_uri, RDFS.label, Literal(final_label, lang="de")))
            g.add((manif_title_uri, ECRM.P102i_is_title_of, manifestation_uri))
        # Lokale Sappho-Digital-ID der Manifestation (eigener Namensraum, weil
        # manif_id ohne inneres bibl mit der ID der Expression übereinstimmt)
        add_sd_identifier(manifestation_uri, f"manifestation_{manif_id}")
        g.add((manifestation_uri, LRMOO.R4_embodies, bibl_uri))
        g.add((bibl_uri, LRMOO.R4i_is_embodied_in, manifestation_uri))

        if inner_is_wd:
            inner_qid = inner_ref.split("/")[-1]
            g.add((manifestation_uri, manif_link, URIRef(inner_ref)))
            if manif_own_ids:
                _add_wd_identifiers(manifestation_uri, inner_qid)

            if not outer_is_wd and entity:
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
                    db_key    = link.rsplit("/", 1)[-1] or "resource"
                    db_id_uri = SD[f"identifier/{db_key}"]
                    if manif_own_ids:
                        g.add((manifestation_uri, ECRM.P1_is_identified_by, db_id_uri))
                        g.add((db_id_uri, RDF.type, ECRM.E42_Identifier))
                        g.add((db_id_uri, RDFS.label, Literal(db_key)))
                        g.add((db_id_uri, ECRM.P1i_identifies, manifestation_uri))
                        g.add((db_id_uri, ECRM.P2_has_type, idtype_dbpedia))
                    g.add((manifestation_uri, manif_link, URIRef(link)))

                # GND
                for gnd in set(get_claim_vals(entity, "P227", expect="str")):
                    gnd = (gnd or "").strip().replace(" ", "")
                    if not gnd:
                        continue
                    gnd_uri = SD[f"identifier/{gnd}"]
                    if manif_own_ids:
                        g.add((manifestation_uri, ECRM.P1_is_identified_by, gnd_uri))
                        g.add((gnd_uri, RDF.type, ECRM.E42_Identifier))
                        g.add((gnd_uri, RDFS.label, Literal(gnd)))
                        g.add((gnd_uri, ECRM.P1i_identifies, manifestation_uri))
                        g.add((gnd_uri, ECRM.P2_has_type, idtype_gnd))
                    g.add((manifestation_uri, manif_link, URIRef(f"https://d-nb.info/gnd/{gnd}")))

                # VIAF
                for viaf in set(get_claim_vals(entity, "P214", expect="str")):
                    viaf = (viaf or "").strip().replace(" ", "")
                    if not viaf:
                        continue
                    viaf_uri = SD[f"identifier/{viaf}"]
                    if manif_own_ids:
                        g.add((manifestation_uri, ECRM.P1_is_identified_by, viaf_uri))
                        g.add((viaf_uri, RDF.type, ECRM.E42_Identifier))
                        g.add((viaf_uri, RDFS.label, Literal(viaf)))
                        g.add((viaf_uri, ECRM.P1i_identifies, manifestation_uri))
                        g.add((viaf_uri, ECRM.P2_has_type, idtype_viaf))
                    g.add((manifestation_uri, manif_link, URIRef(f"https://viaf.org/viaf/{viaf}")))

                # Goodreads
                for gr in set(get_claim_vals(entity, "P8383", expect="str")):
                    gr = (gr or "").strip()
                    if not gr:
                        continue
                    gr_uri = SD[f"identifier/{gr}"]
                    if manif_own_ids:
                        g.add((manifestation_uri, ECRM.P1_is_identified_by, gr_uri))
                        g.add((gr_uri, RDF.type, ECRM.E42_Identifier))
                        g.add((gr_uri, RDFS.label, Literal(gr)))
                        g.add((gr_uri, ECRM.P1i_identifies, manifestation_uri))
                        g.add((gr_uri, ECRM.P2_has_type, idtype_gr))
                    g.add((manifestation_uri, manif_link, URIRef(f"https://www.goodreads.com/work/show/{gr}")))

                # Wikimedia-Bild
                img = next((v for v in get_claim_vals(entity, "P18", expect="auto") if v), None)
                if img:
                    img_url = WDCOM + img.replace(" ", "_")
                    g.add((manifestation_uri, RDFS.seeAlso, URIRef(img_url)))

        elif outer_is_wd and _nested_bibl is None:
            # Nur äußeres bibl, kein inneres: Das Wikidata-Item ist schon per
            # owl:sameAs an die F2 gebunden; owl:sameAs auch an der F3 würde
            # F2 und F3 logisch gleichsetzen, daher nur rdfs:seeAlso
            g.add((manifestation_uri, RDFS.seeAlso, URIRef(outer_ref)))

        g.add((creation_manif_uri, RDF.type, LRMOO.F30_Manifestation_Creation))
        add_bilingual(g, creation_manif_uri,
                      f"Manifestationserstellung von {final_label}",
                      f"Manifestation Creation of {final_label}")
        g.add((creation_manif_uri, LRMOO.R24_created, manifestation_uri))
        g.add((manifestation_uri, LRMOO.R24i_was_created_through, creation_manif_uri))

        # Zeitspanne
        add_timespan(date_published, creation_manif_uri)

        # Erscheinungsort
        for pubplace_el in bibl.findall("tei:pubPlace", namespaces=NSMAP):
            place_qid   = pubplace_el.get("ref")
            place_ref   = PLACE_BY_QID.get(_norm_wd(place_qid), pubplace_el.get("key"))
            place_label = pubplace_el.text.strip() if pubplace_el.text else "Unbekannt"

            place_uri = SD[f"place/{place_ref}"]
            g.add((place_uri, RDF.type, ECRM.E53_Place))
            g.add((place_uri, RDFS.label, Literal(place_label, lang="de")))
            add_sd_identifier(place_uri, place_ref)

            qid_place = None
            if place_qid:
                g.add((place_uri, OWL.sameAs, URIRef(place_qid)))
                if place_qid.startswith("http"):
                    qid_place = place_qid.rstrip("/").split("/")[-1]
                else:
                    qid_place = place_qid.strip()

            if qid_place and qid_place.startswith("Q"):
                place_entity = fetch_wikidata(qid_place)
                for coord_str in set(get_p625_coords_as_string(place_entity)):
                    g.add((place_uri, RDFS.comment, Literal(coord_str)))
                en_label = place_entity.get("labels", {}).get("en", {}).get("value")
                if en_label:
                    g.add((place_uri, RDFS.label, Literal(en_label, lang="en")))

            g.add((place_uri, ECRM.P7i_witnessed, creation_manif_uri))
            g.add((creation_manif_uri, ECRM.P7_took_place_at, place_uri))

        # Verlag
        for pub in bibl.findall("tei:publisher", namespaces=NSMAP):
            if pub.text:
                pub_label  = pub.text.strip()
                pub_ref    = pub.get("ref")
                pub_xml_id = pub.get("key")
                local_key  = pub_xml_id or (pub_ref.split("/")[-1] if pub_ref else pub_label.replace(" ", "_"))
                pub_uri    = SD[f"publisher/{local_key}"]
                g.add((pub_uri, RDF.type, ECRM.E74_Group))
                g.add((pub_uri, RDFS.label, Literal(pub_label, lang="de")))
                add_sd_identifier(pub_uri, local_key if local_key.startswith("publisher_") else f"publisher_{local_key}")
                if pub_ref:
                    g.add((pub_uri, OWL.sameAs, URIRef(pub_ref)))
                g.add((pub_uri, ECRM.P14i_performed, creation_manif_uri))
                g.add((creation_manif_uri, ECRM.P14_carried_out_by, pub_uri))

    # Autor_innen
    for auth in bibl.findall("tei:author", namespaces=NSMAP):
        auth_id = auth.get("key")
        if auth_id:
            person_uri = SD[f"person/{auth_id}"]
            g.add((person_uri, RDF.type, ECRM.E21_Person))
            add_person_names(g, person_uri, PREFERRED_NAMES.get(auth_id))
            g.add((person_uri, ECRM.P14i_performed, creation_expr_uri))
            g.add((creation_expr_uri, ECRM.P14_carried_out_by, person_uri))
            if date_published is not None:
                g.add((person_uri, ECRM.P14i_performed, creation_manif_uri))

    # Gattung
    for genre_note in bibl.findall("tei:note[@type='genre']", namespaces=NSMAP):
        if not (genre_note.text and genre_note.text.strip()):
            continue
        parts = [p.strip() for p in genre_note.text.strip().split("/") if p.strip()]
        for part in parts:
            genre_key = part.rstrip("?").strip()
            if not genre_key:
                continue
            genre_uri = SD[f"genre/{genre_key}"]
            if (genre_uri, RDF.type, ECRM.E55_Type) not in g:
                g.add((genre_uri, RDF.type, ECRM.E55_Type))
                g.add((genre_uri, RDFS.label, Literal(genre_key, lang="de")))
                g.add((genre_uri, ECRM.P2_has_type, genre_type_uri))
                g.add((genre_type_uri, ECRM.P2i_is_type_of, genre_uri))
            g.add((bibl_uri, ECRM.P2_has_type, genre_uri))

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