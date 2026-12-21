override USE_LAMPS: bool = true;
override USE_CATCHER: bool = true;
override USE_NORMALS: bool = true;
override USE_PROGRAMS: bool = true;
override USE_PASSES: bool = true;
override USE_LIGHTING: bool = true;
override USE_MEDIA: bool = true;
override USE_MOTION: bool = true;
override USE_SPECTRAL: bool = true;
override USE_CUTAWAYS: bool = true;
override USE_EDGES: bool = true;
override USE_FIBRES: bool = true;

const RETIRED_BIT: u32 = 0x80000000u;
const RAY_COUNT_MASK: u32 = 0x7fffffffu;
