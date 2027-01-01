// limites du terrain de près (scripts/annexe.gd : AT, DEMI), annexe comprise
const vec2 CORE_AT = vec2(1024.0, 3072.0);
const float core_half = 5120.0;
vec2 core_uv(vec2 p) { return (p - CORE_AT) / (2.0 * core_half) + 0.5; }
