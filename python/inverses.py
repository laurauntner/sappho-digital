"""Ergänzt fehlende inverse Tripel anhand der owl:inverseOf-Paare der Projektontologie."""

from __future__ import annotations

from pathlib import Path

from rdflib import OWL, Graph, URIRef

ONTOLOGY = Path(__file__).resolve().parent.parent / "documentation" / "ontology" / "ontology.ttl"

_PAIRS: dict[URIRef, URIRef] | None = None


def inverse_pairs() -> dict[URIRef, URIRef]:
    """Prädikat -> inverses Prädikat, in beide Richtungen."""
    global _PAIRS
    if _PAIRS is None:
        onto = Graph()
        onto.parse(ONTOLOGY.as_posix(), format="turtle")
        _PAIRS = {}
        for a, b in onto.subject_objects(OWL.inverseOf):
            if isinstance(a, URIRef) and isinstance(b, URIRef):
                _PAIRS[a] = b
                _PAIRS[b] = a
    return _PAIRS


def add_missing_inverses(g: Graph) -> int:
    """Fügt zu jedem Tripel (s, p, o) mit bekanntem Inversen das Tripel (o, p⁻¹, s) hinzu,
    sofern es fehlt. Gibt die Zahl der neuen Tripel zurück."""
    pairs = inverse_pairs()
    missing = [
        (o, pairs[p], s)
        for s, p, o in g
        if p in pairs and isinstance(s, URIRef) and isinstance(o, URIRef) and (o, pairs[p], s) not in g
    ]
    for triple in missing:
        g.add(triple)
    return len(missing)
