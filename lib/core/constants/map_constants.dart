import 'dart:convert';

/// OpenFreeMap's Liberty style — free, unlimited, no API key/signup
/// required. Used for both the trip-detail route map and the privacy-zone
/// picker map.
const openFreeMapLibertyStyle = 'https://tiles.openfreemap.org/styles/liberty';

/// Colour of roads the user has driven on the road map.
const drivenRoadColor = '#FFFFFF';

/// Which road classes count as roads, for drawing and for snapping to them.
const roadClassFilter = [
  'match',
  ['get', 'class'],
  ['motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'minor', 'service', 'track'],
  true,
  false,
];

/// Black background and grey roads, nothing else. The source's TileJSON URL
/// stays valid across tile rebuilds and carries the OSM attribution.
final monochromeRoadStyle = '''
{
  "version": 8,
  "sources": {
    "openmaptiles": {"type": "vector", "url": "https://tiles.openfreemap.org/planet"}
  },
  "layers": [
    {"id": "background", "type": "background", "paint": {"background-color": "#0A0A0A"}},
    {
      "id": "roads",
      "type": "line",
      "source": "openmaptiles",
      "source-layer": "transportation",
      "filter": ${jsonEncode(roadClassFilter)},
      "layout": {"line-cap": "round", "line-join": "round"},
      "paint": {
        "line-color": "#3A3A3A",
        "line-width": ["interpolate", ["linear"], ["zoom"], 8, 0.5, 13, 1.5, 17, 6]
      }
    }
  ]
}
''';
