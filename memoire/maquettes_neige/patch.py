import re,shutil
S='/tmp/claude-0/s/465823952906/scratchpad/neige/jeu/'; O='/home/user/powder/jeu/'
def lit(p): return open(O+p).read()
def r(s,a,b,n=1):
    assert s.count(a)==n,(s.count(a),a[:90]); return s.replace(a,b)
s=lit('shaders/terrain.gdshader')
s=r(s,'global uniform float g_beau;          // 1 en qualité Haute\n','global uniform float g_beau;          // 1 en qualité Haute\n#include "res://shaders/neige_belle.gdshaderinc"\n')
s=r(s,'varying float v_soft;','varying vec3 v_eclat;\nvarying float v_soft;')
i=s.index('#else\nvoid fragment()'); A,B=s[:i],s[i:]
B=r(B,'	float rough = 0.72, drift = 0.0;\n','	float rough = 0.72, drift = 0.0;\n	vec3 alb0 = alb;\n')
B=r(B,'	// Haute : le modelé se lit partout, à l\'ombre aussi : chaque creux et chaque strie prend la couleur du ciel vers lequel il est tourné\n	if (g_beau > 0.5) {','''	if (g_neige > 0.5) {
		vec3 dv = dame > 0.01 ? nw - n : vec3(0.0), mot = alb / alb0; float creux, px = dist * 0.0013 / max(abs(dot(n0, normalize(CAMERA_POSITION_WORLD - p))), 0.12);
		vec3 nb = in_core ? normalize(mix(n0, n, max(0.22, max(smoothstep(0.0, 0.1, mog), smoothstep(0.03, 0.25, m.r))))) : n;
		vec2 pe = nb_relief(p.xz, px, piste, creux) * (1.0 - 0.6 * smoothstep(0.0, 0.2, mog)) * (1.0 - 0.6 * marche);
		nw = normalize(nb + dv - vec3(pe.x, 0.0, pe.y)); alb = nb_blanc(creux, piste) * mix(vec3(1.0), mot, piste);
		if (mog > 0.0) alb *= mix(vec3(1.0), vec3(0.80, 0.88, 0.98), bshade * mog);
		vec2 sx = normalize(g_sun.xz); float la = clamp(dot(nw.xz - nb.xz * 0.5, sx) * 1.5, -1.0, 1.0);      // le modelé se lit aussi à l'ombre
		alb *= la < 0.0 ? mix(vec3(1.0), g_neige > 1.5 && g_neige < 2.5 ? vec3(0.84, 0.90, 1.0) : vec3(0.72, 0.84, 1.0), -la) : mix(vec3(1.0), vec3(1.10, 1.08, 1.05), la);
		if (dc > -0.7 && dc < 0.5) alb *= (1.0 - vec3(0.17, 0.13, 0.05) * face) * (1.0 - vec3(0.06, 0.045, 0.01) * bas);
	} else if (g_beau > 0.5) {''')
B=r(B,'	if (dist < 16.0) alb *=','	if (dist < 16.0 && g_neige < 0.5) alb *=')
B=r(B,'	v_spark = 0.0;\n','''	v_spark = 0.0; v_eclat = vec3(0.0);
	if (g_neige > 0.5) { if (rock < 0.5 && drift < 0.3 && dist < 420.0) v_eclat = nb_eclats(p, normalize(CAMERA_POSITION_WORLD - p), nw, dist, g_sun, dFdx(p.xz), dFdy(p.xz)) * (1.0 - 0.45 * piste) * (1.0 - ground) * (1.0 - smoothstep(0.1, 0.4, forest)); } else
''')
B=r(B,'	SPECULAR = 0.06;\n','	SPECULAR = g_neige > 0.5 ? 0.0 : 0.06;\n')
B=r(B,'void light() {\n	float nl = dot(NORMAL, LIGHT);\n','''void light() {
	float nl = dot(NORMAL, LIGHT);
#ifndef LEGER
	if (g_neige > 0.5) {
		float s = v_soft, w = (g_neige > 1.5 && g_neige < 2.5 ? 0.22 : 0.10) * s, k = max(0.0, (nl + w) / (1.0 + w)), f = 1.0 - max(dot(NORMAL, VIEW), 0.0), ct = pow(max(dot(-VIEW, LIGHT), 0.0), 3.0), nh = max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0);
		vec3 l = mix(LIGHT_COLOR, nb_soleil(LIGHT_COLOR), s) * ATTENUATION * v_sunlit; f *= f;
		vec3 pas = g_neige > 1.5 && g_neige < 2.5 ? vec3(1.12, 0.96, 0.86) : vec3(0.86, 0.98, 1.16);      // la lumière qui traverse : dorée (velours) ou glacée
		DIFFUSE_LIGHT += l * k * mix(vec3(1.0), pas, s * (1.0 - smoothstep(0.0, 0.5, nl))) / PI;
		float nap = g_neige < 1.5 ? 0.050 : (g_neige < 2.5 ? 0.075 : 0.060);
		SPECULAR_LIGHT += l * s * (k * pow(nh, 14.0) * nap * v_sheen + f * f * ct * 0.22 * (g_neige > 1.5 && g_neige < 2.5 ? vec3(1.0, 0.90, 0.74) : vec3(0.95, 0.97, 1.0)));      // chemin de lumière sous le soleil, et rasants qui s'allument
		SPECULAR_LIGHT += l * smoothstep(0.0, 0.15, nl) * v_eclat * (g_neige < 1.5 ? 2.6 : (g_neige < 2.5 ? 2.2 : 3.4));
	} else {
#endif
''')
B=r(B,'	SPECULAR_LIGHT += l * k * (pow(nh, 24.0)','	SPECULAR_LIGHT += l * k * (pow(nh, 24.0)')
j=B.rindex('#endif'); B=B[:j]+'	}\n'+B[j:]
s=A+B; open(S+'shaders/terrain.gdshader','w').write(s)

# sillage : mêmes matières, profil lisse au lieu de facettes
for f,dome in (('sillage','dome > 0.5'),):
    t=lit('shaders/sillage.gdshader')
    t=r(t,'uniform float dome = 0.0;','#include "res://shaders/neige_belle.gdshaderinc"\nuniform float dome = 0.0;')
    t=r(t,'	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);\n','	vec3 ecl = vec3(0.0); float creux = 0.0;\n	if (g_neige > 0.5) {\n		vec2 ax = dFdx(w.xz), ay = dFdy(w.xz); float de = ax.x * ay.y - ax.y * ay.x, ux = dFdx(UV.x), uy = dFdy(UV.x); vec2 g = vec2(ux * ay.y - uy * ax.y, uy * ax.x - ux * ay.x) / (abs(de) < 1e-9 ? 1e-9 : de); g /= max(length(g), 1e-4);\n		float u = UV.x, pe = (smoothstep(0.7, 1.9, u) * (1.0 - smoothstep(2.0, 3.1, u)) * 1.5 - smoothstep(2.9, 4.0, u) * (1.0 - smoothstep(4.2, 5.0, u)) * 0.85); vec2 pn = dome > 0.5 ? (nw.xz / max(nw.y, 0.35)) * -0.42 : g * pe * 0.75;\n		vec3 a = nb_g(q * 2.4), b = nb_g(q * 6.7 + 3.0), c = nb_g(q * 17.0 + 9.0); float px = fwidth(q.x) + fwidth(q.y); pn += (a.yz * 0.30 + b.yz * 0.30 * (1.0 - smoothstep(0.02, 0.10, px)) + c.yz * 0.20 * (1.0 - smoothstep(0.008, 0.04, px))) * corps * (g_neige > 1.5 && g_neige < 2.5 ? 0.7 : 1.0);\n		creux = clamp(0.35 - a.x * 0.6 - b.x * 0.5, 0.0, 1.0); nw = normalize(vec3(-pn.x, 1.0, -pn.y)); ecl = nb_eclats(w, normalize(CAMERA_POSITION_WORLD - w), nw, dist, g_sun, ax, ay) * corps;\n	}\n	v_ecl = ecl;\n	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);\n')
    t=r(t,'	ALBEDO = mix(vec3(0.42, 0.52, 0.74), alb, corps);','	if (g_neige > 0.5) { float la = clamp(dot(nw.xz, normalize(g_sun.xz)) * 1.2, -1.0, 1.0); alb = nb_blanc(creux, 0.0) * (la < 0.0 ? mix(vec3(1.0), vec3(0.72, 0.84, 1.0), -la) : mix(vec3(1.0), vec3(1.10, 1.08, 1.05), la)); }\n	ALBEDO = mix(vec3(0.42, 0.52, 0.74) * (g_neige > 0.5 ? 0.85 : 1.0), alb, corps);')
    t=r(t,'varying float v_haut;','varying float v_haut; varying vec3 v_ecl;')
    t=r(t,'	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION','	if (g_neige > 0.5) SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * v_sunlit * smoothstep(0.0, 0.15, nl) * v_ecl * 3.0;\n	DIFFUSE_LIGHT += (g_neige > 0.5 ? nb_soleil(LIGHT_COLOR) : LIGHT_COLOR) * ATTENUATION')
    open(S+'shaders/sillage.gdshader','w').write(t)
