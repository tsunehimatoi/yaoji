# Earth textures

The day, night, and surface textures are derived from the Earth assets used by
the official Three.js WebGPU Earth example:

- https://threejs.org/examples/#webgpu_tsl_earth
- https://github.com/mrdoob/three.js/tree/dev/examples/textures/planets

The texture imagery is credited by that example to Solar System Scope.

The scientific globe loads three 4096 × 2048 textures:

- `earth_day_4096.jpg`: daylight base colour
- `earth_night_4096.jpg`: city lights
- `earth_normal_height_4096.png`: packed linear surface data

The packed surface texture stores tangent-space normal X/Y in red/green,
height in blue, and 255 in alpha. Its normal channels were downsampled from
the Solar System Scope 8K normal map; height came from the red channel of the
Three.js 4K bump/roughness/cloud texture. Roughness is derived at runtime from
height and normal slope. Cloud, roughness-map, specular-map, and metallic
channels are not bundled or rendered.

These textures are distributed under CC BY 4.0:

- https://www.solarsystemscope.com/textures/
- https://creativecommons.org/licenses/by/4.0/

`earth_apollo17_1024.jpg` is the Apollo 17 Blue Marble photograph used by the
two-dimensional moon-phase geometry:

- https://svs.gsfc.nasa.gov/30613/
- Image courtesy of the Earth Science and Remote Sensing Unit, NASA Johnson
  Space Center.
