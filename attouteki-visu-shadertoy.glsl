// attouteki-visu.frag の Shadertoy 版。このファイル全体を「Buffer A」に貼る
//
// 設定
//   Buffer A の iChannel0 : Buffer A（自分自身）、Filter は linear、Wrap は clamp
//   Image    の iChannel0 : Buffer A
//
// 「Image」には次のコードを貼る
//   void mainImage(out vec4 fragColor, in vec2 fragCoord) {
//     fragColor = vec4(texelFetch(iChannel0, ivec2(fragCoord), 0).rgb, 1.0);
//   }

// ==== 右下の拍番号（1〜32）: 1 で表示、0 で非表示 ====
#define SHOW_BEAT 1
#define resolution iResolution.xy
#define time iTime

// ---- 調整用パラメータ ----
#define VOL_STEPS 40        // 光の筋のステップ数（重いときは減らす）
#define CROSS_STEPS 44      // 十字を調べるマス目の数（増やすと奥まで見える）
#define FIELD_STEPS 48      // Cube の空間で調べるマス目の数
#define BLOOM_SAMPLES 200   // Bloom のサンプル数（ざらつくときは増やす）
const float LIGHT_SIDE   = 6.76;                  // 中央から右上の角の方向へ、ライトを離す距離
const float LIGHT_FRONT  = 2.0;                   // ライトを手前に出す距離
const vec3  LIGHT_TARGET = vec3(0.0);
const vec3  LIGHT_COL    = vec3(1.0, 0.86, 0.68);
const float LIGHT_POWER  = 47.0;
const float LIGHT_RADIUS = 0.16;                  // 大きいほど影の縁がぼける
const float CONE_IN      = 0.972;                 // cos(内側の角度)
const float CONE_OUT     = 0.935;                 // cos(外側の角度)
const float FOG          = 0.13;                  // 霧の濃さ
const float SPOT_START   = 2.3;                   // 光の始まりの細さ（0 で通常の円錐。2.7 未満で、上げるほど細い）
const float SPOT_KEEP    = 6.4;                   // ライトからこの距離で CONE_IN / CONE_OUT どおりの太さになる（下げるほど終点が広がる）
const float VOL_LIGHT    = 1.5;                   // 空気中の光の明るさ
const float VOL_DEPTH    = 0.85;                  // 霧の層の厚み（薄いほど Cube の影が黒くなる）
const float VOL_FALL     = 0.9;                   // 光が遠くで弱まる速さ（下げるほど光が長く伸びる）
const float BPM          = 105.0;                 // 曲のテンポ
const float CUT_BEATS    = 1.0;                   // 何拍ごとにハードカットするか
const float BEAT_OFFSET  = 0.0;                   // 曲の 1 拍目の時刻（秒）。曲とずれるときに合わせる
const float CAM_MOVE     = 0.88;                  // 1 カットのうちカメラが動く割合。残りは止まる
const float FLICKER      = 0.14;                  // フィルム風の明滅の強さ（0 でなし。0.14 なら最大 14% 暗くなる）
const float FLICKER_FPS  = 24.0;                  // 明滅が切り替わる速さ（1 秒あたりの回数）
const float RADIAL_BLUR  = 0.06;                  // 画面の外側ほど強い、放射状のブラーの長さ（0 でなし）
const float CHROMA       = 0.05;                  // 画面の外側ほど強い、色のずれ（0 でなし）
const float EDGE_MIX     = 0.80;                  // 画面の端で前のフレームを混ぜる割合。上の 2 つの濃さになる
const float SHAKE        = 0.35;                 // 手ぶれの大きさ（画面の高さの半分を 1 とする。0 でなし）
const float SHAKE_ROLL   = 0.012;                 // 手ぶれによる傾き（ラジアン）
const float SHAKE_SPEED  = .6;                   // 手ぶれの速さ（1 秒あたりの揺れの回数の目安）
const float CAM_ROLL     = 1.0;                   // カメラの回転（roll）の強さ。0 で回転なし、マイナスで逆回り
const float MOTION_BLUR  = 0.65;                   // 前のフレームを混ぜる割合（0 でなし。上げるほど残像が長い）
const float FRAME_SIZE   = 0.46;                  // 8 拍目の小さなフレームの大きさ（画面に対する割合）
const vec3  FRAME_BG     = vec3(0.8, 0.8, 0.8);  // フレームの外側の色（黒に近い紫紺）
const float FRAME_OPEN   = 0.22;                  // フレームが横線から上下に開ききるまでの時間（秒）
const float BORDER       = 0.45;                  // 画面に常に重ねる枠線の濃さ（1 で不透明、0 でなし）。8 拍目は黒、ほかは白
const float BORDER_POS   = 0.12;                  // 画面の端から枠線までの距離（画面の高さの半分を 1 とする）
const float BORDER_WIDTH = 0.006;                 // 枠線の太さ（同上。1 画素より細くはならない）
const float BORDER_CHROMA = 0.0015;               // 枠線の色のずれ。画面の中心から遠いほど大きい（0 でなし）
const float STRIPE       = 0.35;                  // 枠線の上下に出す斜めストライプの帯の濃さ（1 で不透明、0 でなし）
const float STRIPE_OUTSIDE = 1.0;                 // 帯を出す場所（1 で枠線の外側、0 で内側）
const float STRIPE_HEIGHT = 0.07;                 // 帯の高さ（画面の高さの半分を 1 とする。以下同じ）
const float STRIPE_GAP   = 0.03;                  // 枠線と帯のすき間
const float STRIPE_WIDTH = 0.03;                  // 縞 1 本の太さ。縞の間隔も同じ幅
const float STRIPE_SPEED = 0.10;                  // 縞が流れる速さ（1 秒あたり）。上は右へ、下は左へ。マイナスで逆、0 で止まる
const float SPINNER      = 0.35;                  // 輪と X 字の濃さ（0 でなし）
const float SPINNER_EVERY = 2.0;                  // 輪か X 字を出す間隔（秒）
const float SPINNER_SHOW = 1.0;                   // 出てから消えるまでの時間（秒）
const float SPINNER_TWO  = 0.5;                   // 2 個目も出る確率（0 でいつも 1 個、1 でいつも 2 個）
const float SPINNER_MIN  = 0.05;                  // いちばん小さいときの半径（画面の高さの半分を 1 とする）
const float SPINNER_MAX  = 0.70;                  // いちばん大きいときの半径
const float SPINNER_WIDTH = 0.006;                // 線の太さ（枠線の BORDER_WIDTH と同じ単位。1 画素より細くはならない）
const float SPINNER_GAP  = 0.05;                  // 枠線と、輪や X 字とのすき間の最小値
const float GRID         = 3.0;                   // 25・27 拍目に同じ映像を並べる数（縦横それぞれ。1 で並べない）
const float MIRROR       = -1.0;                  // 26・28 拍目のミラーで使う側（-1 で左半分を右へ、1 で右半分を左へ映す。0 でミラーなし）
const float FIELD_GAP    = 1.0;                   // Cube の空間に並ぶ Cube の間隔
const float FIELD_CUBE   = 0.26;                  // Cube の空間の Cube の大きさ（通常の Cube を 1 とする。FIELD_GAP の 0.4 倍未満）
const float FIELD_FADE   = 0.150;                 // Cube の空間の Cube が奥で消えていく速さ
const float SPIN         = 0.35;                  // Cube の回転の速さ（ラジアン/秒）
const float TILT         = 0.5;                   // Cube の傾き（上面を手前に向ける）
const vec3  CUBE_SIZE    = vec3(0.7);
const float CROSS_GAP    = 1.1;                   // 十字の間隔
const float CROSS_LEN    = 0.4;                 // 十字の腕の長さ（CROSS_GAP の半分未満）
const float CROSS_WIDTH  = 0.014;                // 線の太さ（半径）
const float CROSS_ALPHA  = 0.75;                  // 十字の不透明度（下げるほど透ける）
const float CROSS_LIGHT  = 1.6;                   // ライトが当たった十字の明るさ
const float CROSS_AMB    = 0.10;                  // ライトの外にある十字の明るさ
const float CROSS_FADE   = 0.10;                  // 遠くの十字が消えていく速さ
const float CROSS_CLEAR  = 1.4;                   // 中央の Cube のまわりで十字を置かない半径
const float FAR          = 30.0;                  // 描画する最大の距離
const float CUBE_LIGHT   = 4.6;                   // Cube に当たる光の強さ（光の筋の明るさは変わらない）
const vec3  ALBEDO       = vec3(0.13, 0.126, 0.12);
const float ROUGHNESS    = 0.30;                  // 小さいほどハイライトが鋭い
const float F0           = 0.22;                  // 正面からの反射率（金属は 0.5 以上）
const float SPECULAR     = 2.5;                   // ハイライトの強さ
const float BEVEL        = 36.0;                  // 角の丸み（小さいほど丸く見える）
const float HIGHLIGHT    = 0.45;                  // これより明るい反射を抑える（上げると白く飛びやすい）
const float BLOOM        = 3.6;                   // Bloom の強さ
const float BLOOM_RADIUS = 0.60;                  // Bloom の広がり（画面の高さの半分 = 1）
const float BLOOM_MIN    = 0.22;                  // これより明るい部分だけがにじむ

mat2 rot(float a) {
  float c = cos(a), s = sin(a);
  return mat2(c, s, -s, c);
}

vec3 lightPos;  // ライトの位置。画面の右上の角と中央を結ぶ線上に、main() で置く
float viewScale = 1.0;  // 縮小して映すときの倍率。十字の線の太さを画素に合わせるために使う
mat3 cubeRot;  // ワールド座標から Cube の座標への回転。main() で毎フレーム設定

mat3 rotX(float a) {
  float c = cos(a), s = sin(a);
  return mat3(1, 0, 0, 0, c, s, 0, -s, c);
}

mat3 rotY(float a) {
  float c = cos(a), s = sin(a);
  return mat3(c, 0, -s, 0, 1, 0, s, 0, c);
}

mat3 rotZ(float a) {
  float c = cos(a), s = sin(a);
  return mat3(c, s, 0, -s, c, 0, 0, 0, 1);
}

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// Cube との交差判定。x: 手前の距離, y: 奥の距離（当たらなければ x > y）
vec2 hitCube(vec3 ro, vec3 rd, out vec3 n) {
  ro = cubeRot * ro;
  rd = cubeRot * rd;
  rd += vec3(lessThan(abs(rd), vec3(1e-5))) * 1e-5;
  vec3 m = 1.0 / rd;
  vec3 k = abs(m) * CUBE_SIZE;
  vec3 t1 = -m * ro - k;
  vec3 t2 = -m * ro + k;
  float tN = max(max(t1.x, t1.y), t1.z);
  float tF = min(min(t2.x, t2.y), t2.z);
  n = -sign(rd) * step(t1.yzx, t1.xyz) * step(t1.zxy, t1.xyz);
  n = n * cubeRot;  // 逆回転
  return vec2(tN, tF);
}

// p からライト上の点 l が見えれば 1、Cube に遮られていれば 0
float visible(vec3 p, vec3 l) {
  vec3 n;
  vec3 d = l - p;
  float len = length(d);
  vec2 h = hitCube(p, d / len, n);
  return (h.x < h.y && h.y > 0.0 && h.x < len) ? 0.0 : 1.0;
}

// スポットライトの円錐。中が 1、外が 0。spot() はさらに距離で弱める
float cone(vec3 p) {
  vec3 d = p - lightPos;
  // 画面を正方形に引き伸ばした空間で円錐を作る。対角線の両側が対称になり、
  // 横長の画面でも左上と右下の暗い部分が同じ面積になる
  float k = sqrt(resolution.x / resolution.y);
  vec3 sq = vec3(1.0 / k, k, 1.0);
  vec3 ds = d * sq;
  vec3 ax = normalize((LIGHT_TARGET - lightPos) * sq);
  float z = dot(ds, ax);
  if (z <= SPOT_START) return 0.0;
  // 光の始まりほど円錐を細くする
  float w = length(ds - ax * z) * (SPOT_KEEP - SPOT_START) / (SPOT_KEEP * (z - SPOT_START));
  float c = 1.0 / sqrt(1.0 + w * w);
  return smoothstep(CONE_OUT, CONE_IN, c);
}

float spot(vec3 p) {
  vec3 d = p - lightPos;
  return cone(p) / dot(d, d);
}

// ライトの大きさのぶんだけ位置をずらす
vec3 lightPoint(float a, float b) {
  float z = b * 2.0 - 1.0;
  a *= 6.2831853;
  return lightPos + LIGHT_RADIUS * vec3(sqrt(1.0 - z * z) * vec2(cos(a), sin(a)), z);
}

// 光沢のある Cube の表面。凸な形なので、自分自身の影は dot(n, l) だけで決まる
vec3 shadeCube(vec3 p, vec3 n, vec3 rd) {
  // 角の近くだけ法線を曲げて、丸く面取りしたように見せる
  vec3 q = cubeRot * p / CUBE_SIZE;
  vec3 b = normalize(sign(q) * pow(min(abs(q), 1.0), vec3(BEVEL))) * cubeRot;
  // ほぼ真横を向いた面は 1 画素未満になり、反射が点線状にちらつくので弱める
  float nf = max(dot(n, -rd), 1e-3);
  float side = smoothstep(0.02, 0.10, nf);
  n = normalize(mix(n, b, 0.85 * side));
  side *= smoothstep(0.2, 0.9, dot(n, -rd) / nf);  // 角の丸みで奥を向いた縁も弱める（平らな部分は変わらない）

  vec3 l = normalize(lightPos - p);
  vec3 v = -rd;
  vec3 h = normalize(l + v);
  float nl = max(dot(n, l), 0.0);
  float nv = max(dot(n, v), 0.02);
  float nh = max(dot(n, h), 0.0);
  float e = spot(p) * LIGHT_POWER * CUBE_LIGHT;

  // GGX のハイライト
  float a = ROUGHNESS * ROUGHNESS;
  float a2 = a * a;
  float k = nh * nh * (a2 - 1.0) + 1.0;
  float D = a2 / (3.14159265 * k * k);
  float V = 0.25 / (mix(a, 1.0, nl) * mix(a, 1.0, nv));
  float F = F0 + (1.0 - F0) * pow(1.0 - max(dot(h, v), 0.0), 5.0);

  // 周囲の映り込み: 右上の光の筋と、ごく弱い環境光
  vec3 r = reflect(rd, n);
  float fr = F0 + (1.0 - F0) * pow(1.0 - nv, 5.0);
  float glow = pow(max(dot(r, l), 0.0), 7.0) * 5.0;
  // 並んだ細長い照明の映り込み。Cube が回ると面の上を流れる
  float band = smoothstep(-0.3, 1.0, sin(dot(r, normalize(vec3(0.8, -0.35, 0.5))) * 10.0 + 0.6));
  band *= smoothstep(-0.35, 0.9, dot(r, l)) * 5.5;
  vec3 env = LIGHT_COL * (glow + band)
           + mix(vec3(0.015, 0.018, 0.03), vec3(0.10, 0.12, 0.17), r.y * 0.5 + 0.5);

  vec3 amb = mix(vec3(0.010, 0.012, 0.020), vec3(0.030, 0.034, 0.050), n.y * 0.5 + 0.5);
  return ALBEDO * (LIGHT_COL * e * nl + amb)
       + LIGHT_COL * e * nl * D * V * F * SPECULAR * side
       + env * fr * side;
}

float easeInOutCubic(float x) {
  float y = 2.0 - 2.0 * x;
  return x < 0.5 ? 4.0 * x * x * x : 1.0 - y * y * y * 0.5;
}

// x: 何番目のカットか, y: カットが始まってからの時間（秒）
vec2 cutTime(float t) {
  float len = CUT_BEATS * 60.0 / BPM;
  float n = floor((t - BEAT_OFFSET) / len);
  return vec2(n, t - BEAT_OFFSET - n * len);
}

// 各カットの始点 a と終点 b
// x: 横の角度（0 が正面、マイナスが左）, y: 縦の角度, z: Cube からの距離, w: 画面の傾き
// ライトの真正面と真裏（横 1.24, 縦 0.49 とその反対側）は避ける
void camShot(float i, out vec4 a, out vec4 b) {
  if (i < 0.5) { a = vec4(-0.55,  0.10,  6.40, -0.45); b = vec4( 0.15,  0.00,  3.40,  0.06); }  // 正面へ寄る
  else if (i < 1.5) { a = vec4(-2.90,  0.50,  3.40,  0.70); b = vec4(-2.20,  0.35,  5.20, -0.15); }  // 裏の上から引く
  else if (i < 2.5) { a = vec4( 0.50, -0.70,  4.60, -0.60); b = vec4(-0.35, -0.35,  3.20,  0.30); }  // 下を回り込む
  else if (i < 3.5) { a = vec4(-1.30,  0.90,  6.50,  0.90); b = vec4(-0.50,  0.55,  3.80, -0.10); }  // 左上から寄る
  else if (i < 4.5) { a = vec4( 2.60, -0.35,  3.30, -0.50); b = vec4( 3.40, -0.10,  5.00,  0.35); }  // 裏の右から引く
  else if (i < 5.5) { a = vec4(-1.15,  0.25,  3.10,  0.75); b = vec4(-0.75, -0.15,  4.80,  0.00); }  // 左横から引く
  else if (i < 6.5) { a = vec4( 0.35,  1.10,  3.60, -1.30); b = vec4(-0.30,  0.70,  6.80,  0.10); }  // 真上寄りから引く
  else { a = vec4(-3.60, -0.60,  6.20,  0.80); b = vec4(-2.90, -0.20,  3.20, -0.25); }  // 裏の下から寄る
}

void camera(float t, out vec3 ro, out vec3 ta, out float roll, out float zoom) {
  vec2 cut = cutTime(t);
  float x = clamp(cut.y / (CUT_BEATS * 60.0 / BPM * CAM_MOVE), 0.0, 1.0);

  // カットが変わると、前の終点とは別の始点へ一瞬で飛ぶ
  vec4 a, b;
  camShot(mod(cut.x, 8.0), a, b);
  vec4 c = mix(a, b, easeInOutCubic(x));

  // 角度と距離で動かすので、途中で Cube にぶつからない
  ro = c.z * vec3(sin(c.x) * cos(c.y), sin(c.y), cos(c.x) * cos(c.y));
  ta = vec3(0.0);  // 常に Cube の中心を見る
  roll = c.w * CAM_ROLL;
  zoom = 2.1;
}

// カメラの位置と向き。setCamera() で毎フレーム設定
vec3 camPos;
mat3 camMat;
float camZoom, camRoll;

void setCamera(float t) {
  vec3 ta;
  camera(t, camPos, ta, camRoll, camZoom);
  vec3 f = normalize(ta - camPos);
  vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
  camMat = mat3(s, cross(s, f), f);
}

vec3 rayDir(vec2 p) {
  return normalize(camMat * vec3(rot(camRoll) * p, camZoom));
}

// Cube の表面だけを描く。当たらなければ黒を返し、d は変えない
vec3 surface(vec3 rd, inout float d) {
  vec3 n;
  vec2 h = hitCube(camPos, rd, n);
  if (h.x > h.y || h.x < 0.0) return vec3(0.0);
  d = h.x;
  vec3 c = shadeCube(camPos + rd * d, n, rd) * exp(-d * FOG);
  // 反射が正面に来ても面の濃淡が残るよう、明るすぎる部分をなだらかに抑える
  float m = max(c.r, max(c.g, c.b));
  float o = max(m - HIGHLIGHT, 0.0);
  return c * (m - o + o / (1.0 + 2.5 * o)) / max(m, 1e-4);
}

// 周囲の明るい面を集めてにじませる（中心ほど密にサンプリング）
vec3 bloom(vec2 p, float rnd) {
  // Cube が遠く小さいときは、にじみも同じ割合で小さくする
  float rad = BLOOM_RADIUS * min(5.2 / length(camPos), 1.6);
  vec3 acc = vec3(0.0);
  for (int i = 0; i < BLOOM_SAMPLES; i++) {
    float u = (float(i) + rnd) / float(BLOOM_SAMPLES);
    float a = float(i) * 2.3999632 + rnd * 6.2831853;
    float d = FAR;
    vec3 c = surface(rayDir(p + rad * u * sqrt(u) * vec2(cos(a), sin(a))), d);
    float m = max(c.r, max(c.g, c.b));
    // 細い角のハイライトが点々と散らないよう、明るさに上限を付ける
    acc += c * clamp(m - BLOOM_MIN, 0.0, 0.6) / max(m, 1e-4);
  }
  return acc / float(BLOOM_SAMPLES) * BLOOM;
}

// 中心 c、軸 e の線分と視線との最短距離。x: 距離, y: 視線上の位置
vec2 raySegment(vec3 w, vec3 rd, vec3 e) {
  float b = dot(rd, e);
  float k = dot(rd, w);
  float s = clamp((dot(w, e) - b * k) / max(1.0 - b * b, 1e-4), -CROSS_LEN, CROSS_LEN);
  float t = max(s * b - k, 0.0);
  return vec2(length(w + rd * t - e * s), t);
}

// 格子状に無限に並ぶ十字。視線が通るマス目を手前から順に調べて重ねる
// rgb: 色, a: 背後が透ける割合
vec4 crosses(vec3 ro, vec3 rd, float tMax) {
  rd += vec3(lessThan(abs(rd), vec3(1e-5))) * 1e-5;
  float px = 2.0 * viewScale / (camZoom * min(resolution.x, resolution.y));  // 距離 1 での 1 画素の大きさ
  vec3 cell = floor(ro / CROSS_GAP);
  vec3 sgn = sign(rd);
  vec3 dt = CROSS_GAP / abs(rd);
  vec3 side = ((cell + 0.5 + 0.5 * sgn) * CROSS_GAP - ro) / rd;
  vec4 acc = vec4(0.0, 0.0, 0.0, 1.0);

  for (int i = 0; i < CROSS_STEPS; i++) {
    vec3 c = (cell + 0.5) * CROSS_GAP;
    if (length(c) > CROSS_CLEAR) {
      vec3 w = ro - c;
      vec2 h = raySegment(w, rd, vec3(1.0, 0.0, 0.0));
      vec2 hy = raySegment(w, rd, vec3(0.0, 1.0, 0.0));
      vec2 hz = raySegment(w, rd, vec3(0.0, 0.0, 1.0));
      if (hy.x < h.x) h = hy;
      if (hz.x < h.x) h = hz;

      // 1 画素より細い線は、太さを保ったまま暗くしてちらつきを防ぐ
      float foot = px * h.y;
      float wid = max(CROSS_WIDTH, foot * 0.6);
      float a = (1.0 - smoothstep(wid - foot * 0.5, wid + foot * 0.5, h.x)) * CROSS_WIDTH / wid;
      a *= CROSS_ALPHA * smoothstep(1.8, 3.6, h.y);  // カメラに近い十字は太く見えるので薄くする
      if (a > 0.001 && h.y < tMax) {
        vec3 q = ro + rd * h.y;
        vec3 e = LIGHT_COL * spot(q) * LIGHT_POWER * CROSS_LIGHT;  // Cube の影は受けない
        e += vec3(0.80, 0.88, 1.0) * CROSS_AMB;
        acc.rgb += acc.a * a * e * exp(-h.y * CROSS_FADE);
        acc.a *= 1.0 - a;
      }
    }
    // 次のマス目へ
    vec3 m = step(side.xyz, side.yzx) * step(side.xyz, side.zxy);
    if (min(side.x, min(side.y, side.z)) > tMax) break;
    side += m * dt;
    cell += m * sgn;
  }
  return acc;
}

vec3 render(vec2 p, float t, float rnd) {
  setCamera(t);
  vec3 ro = camPos;
  vec3 rd = rayDir(p);
  float d = FAR;
  vec3 col = surface(rd, d);
  vec4 cr = crosses(ro, rd, d < FAR ? d : 1e3);  // Cube の奥にある十字は隠れる
  col = col * cr.a + cr.rgb;

  // 空気中の光: 視線上の各点にライトが届いているかを足し合わせる
  // 霧は、ライトと Cube を通る平面のまわりに集める。影もこの平面に沿って伸びるので、
  // 手前や奥の明るい霧に埋もれず黒く見える
  vec3 l0 = lightPos;
  vec3 ld = normalize(l0);
  // 平面は常にカメラのほうへ向ける。横や裏から見ても光の筋が見える
  vec3 cv = normalize(ro);
  vec3 pn = normalize(cv - ld * dot(cv, ld));
  float nd = min(dot(rd, pn), -0.05);
  float mid = -dot(ro, pn) / nd;
  float ext = 2.2 * VOL_DEPTH / -nd;
  float ta = clamp(mid - ext, 0.0, d);
  float tb = clamp(mid + ext, 0.0, d);
  float st = (tb - ta) / float(VOL_STEPS);
  float acc = 0.0;
  float inBeam = 0.0, total = 1e-4;  // この画素がスポットライトの中にある割合
  for (int i = 0; i < VOL_STEPS; i++) {
    float fi = float(i);
    float x = ta + (fi + fract(rnd + fi * 0.618034)) * st;
    vec3 q = ro + rd * x;
    float h = dot(q, pn) / VOL_DEPTH;
    vec3 dl = l0 - q;
    float r2 = dot(dl, dl);
    float w = exp(-h * h);
    float cn = cone(q);
    inBeam += cn * w;
    total += w;
    float e = cn * w / (63.0 * pow(sqrt(r2) / 7.0, VOL_FALL));  // Cube のあたり（距離 7）の明るさを基準にする
    if (e > 0.0) {
      float g = 0.35;  // 前方散乱の強さ
      float mu = dot(rd, dl / sqrt(r2));
      float ph = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
      vec3 l = lightPoint(fract(rnd + fi * 0.754878), fract(rnd + fi * 0.569840));
      acc += e * ph * visible(q, l) * 0.51 * exp(-(x - 5.2) * 0.03);  // 奥の光も見えるよう、霧での減衰は弱め
    }
  }
  col += LIGHT_COL * acc * st * FOG * LIGHT_POWER * VOL_LIGHT;
  // もともと明るい面には Bloom を弱く足し、面の濃淡を残す
  float lum = max(col.r, max(col.g, col.b));
  // にじみも空気中の光なので、スポットライトの外には出さない
  float beam = d < FAR ? 1.0 : inBeam / total;
  col += bloom(p, rnd) * beam / (1.0 + 7.0 * lum * lum);
  return col;
}

// 小さな Cube が格子状に無限に並ぶ空間。視線が通るマス目を手前から調べ、最初に当たった Cube を描く
vec3 cubeField(vec3 ro, vec3 rd, float t) {
  rd += vec3(lessThan(abs(rd), vec3(1e-5))) * 1e-5;
  // 奥の霞。ライトのある右上ほど明るい
  float g = max(dot(rd, normalize(lightPos)) * 0.5 + 0.5, 0.0);
  vec3 haze = LIGHT_COL * (0.015 + 0.16 * g * g * g);

  vec3 cell = floor(ro / FIELD_GAP);
  vec3 sgn = sign(rd);
  vec3 dt = FIELD_GAP / abs(rd);
  vec3 side = ((cell + 0.5 + 0.5 * sgn) * FIELD_GAP - ro) / rd;
  for (int i = 0; i < FIELD_STEPS; i++) {
    vec3 o = (ro - (cell + 0.5) * FIELD_GAP) / FIELD_CUBE;
    // Cube を包む球を通る視線だけ、詳しく調べる
    float b = dot(o, rd);
    if (dot(o, o) - b * b < 1.5) {
      float h = hash(cell.xy + cell.z * 17.0) * 6.2831853;
      cubeRot = rotY(t * SPIN * 3.0 + h) * rotX(-TILT + sin(h * 3.0) * 0.5);
      vec3 n;
      vec2 d = hitCube(o, rd, n);
      if (d.x < d.y && d.x > 0.0) {
        vec3 c = shadeCube(o + rd * d.x, n, rd) * 0.6;
        return mix(haze, c, exp(-d.x * FIELD_CUBE * FIELD_FADE));
      }
    }
    vec3 m = step(side.xyz, side.yzx) * step(side.xyz, side.zxy);
    side += m * dt;
    cell += m * sgn;
  }
  return haze;
}

// Cube の列の間を通り抜けるカメラ。
// again が false なら 7 拍目（後ろへ引く）、true なら 13・14・26・28 拍目（前へ進む）
// Cube の回転もカットの頭から数えるので、同じカメラなら毎回まったく同じ映像になる
vec3 fieldShot(vec2 p, float cutT, bool again) {
  float e = easeInOutCubic(clamp(cutT / (CUT_BEATS * 60.0 / BPM * CAM_MOVE), 0.0, 1.0));
  // x: 前後の位置, y: 横の向き, z: 縦の向き, w: 傾き
  vec4 c = again ? mix(vec4( 2.5,  0.50, -0.28, -0.55), vec4(-2.0, -0.22,  0.16,  0.12), e)
                 : mix(vec4(-7.0, -0.45,  0.25,  0.65), vec4(-2.0,  0.25, -0.15, -0.12), e);
  vec3 ro = vec3(0.0, 0.0, c.x);
  float yaw = c.y;
  float pitch = c.z;
  vec3 f = vec3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch));
  vec3 s = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
  mat3 m = mat3(s, cross(s, f), f);
  p = rot(c.w * CAM_ROLL) * p;
  return cubeField(ro, normalize(m * vec3(p, 1.5)), cutT);
}

float smoothNoise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
             mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 手ぶれ。ゆっくり大きな揺れに、細かい揺れを少し足して、画面の座標をずらす
vec2 shake(vec2 p, float t) {
  t *= SHAKE_SPEED;
  vec3 n = vec3(smoothNoise(vec2(t, 1.5)), smoothNoise(vec2(t, 5.5)), smoothNoise(vec2(t, 9.5))) - 0.5;
  n += 0.35 * (vec3(smoothNoise(vec2(t * 3.7, 13.5)), smoothNoise(vec2(t * 3.7, 17.5)), smoothNoise(vec2(t * 3.7, 21.5))) - 0.5);
  return rot(n.z * 2.0 * SHAKE_ROLL) * p + n.xy * 2.0 * SHAKE;
}

// 画面全体に掛ける明滅。1 / FLICKER_FPS 秒ごとにランダムな明るさへ切り替わる
float flicker(float t) {
  return 1.0 - FLICKER * hash(vec2(floor(t * FLICKER_FPS), 7.0));
}

// 8 拍目のフレームが開いている割合
float frameOpen(float t) {
  float o = 1.0 - clamp(t / FRAME_OPEN, 0.0, 1.0);
  return mix(0.03, 1.0, 1.0 - o * o * o);
}

// 数字 1 文字（横 3 x 縦 5 マス）。q はマス単位の座標で、左下が原点
float digit(vec2 q, float n) {
  if (q.x < 0.0 || q.x >= 3.0 || q.y < 0.0 || q.y >= 5.0) return 0.0;
  float bits = 0.0;
  if (n < 0.5) bits = 31599.0;
  else if (n < 1.5) bits = 11415.0;
  else if (n < 2.5) bits = 29671.0;
  else if (n < 3.5) bits = 29647.0;
  else if (n < 4.5) bits = 23497.0;
  else if (n < 5.5) bits = 31183.0;
  else if (n < 6.5) bits = 31215.0;
  else if (n < 7.5) bits = 29257.0;
  else if (n < 8.5) bits = 31727.0;
  else if (n < 9.5) bits = 31695.0;
  float k = floor(q.y) * 3.0 + 2.0 - floor(q.x);
  return mod(floor(bits / exp2(k) + 0.001), 2.0);
}

// 画面を GRID x GRID に分け、各マスの中の座標（画面全体と同じ範囲）に直す
vec2 gridCoord(vec2 p) {
  vec2 a = resolution / min(resolution.x, resolution.y);
  return (fract((p / a * 0.5 + 0.5) * GRID) * 2.0 - 1.0) * a;
}

// 円形のスピナーか X 字を、SPINNER_EVERY 秒ごとに出す
// second が false なら毎回出る 1 個目、true ならときどき少し遅れて反対側に出る 2 個目
// 種類、場所、大きさは毎回ランダム。size は枠線の幅と高さの半分
float marker(vec2 p, vec2 size, bool second) {
  float n = mod(floor(time / SPINNER_EVERY), 128.0);
  float t = mod(time, SPINNER_EVERY);
  float beat = mod(floor((time - BEAT_OFFSET) * BPM / 60.0), 32.0) + 1.0;
  float seed = 0.0;
  if (second) {
    if (hash(vec2(n, 90.0)) >= SPINNER_TWO) return 0.0;
    t -= hash(vec2(n, 77.0)) * 0.6 * (SPINNER_EVERY - SPINNER_SHOW);  // 遅れて出る時間
    seed = 100.0;
  }
  if (t < 0.0 || t > SPINNER_SHOW || beat == 8.0) return 0.0;  // 8 拍目は出さない

  float big = hash(vec2(n, seed + 5.0));
  big *= big;  // 大きいものほど出にくくする
  float radius = mix(SPINNER_MIN, SPINNER_MAX, big);
  // 枠線からはみ出さない範囲で、中央寄りを避けて置く
  vec2 c = vec2(hash(vec2(n, 48.0)), hash(vec2(n, 21.0))) * 2.0 - 1.0;
  float m = max(max(abs(c.x), abs(c.y)), 1e-3);
  c *= mix(0.66, 1.0, m) / m;
  if (second) c = -c;  // 1 個目の反対側
  vec2 q = p - c * max(size - SPINNER_GAP - radius, 0.0);

  float px = 2.0 / min(resolution.x, resolution.y);
  float w = max(SPINNER_WIDTH, px) * 0.5;  // 線の太さの半分

  float shape;
  if (hash(vec2(n, seed + 212.0)) < 0.5) {
    // 輪: 光が 1 秒で時計回りに 1 周する
    float behind = fract(t - atan(q.x, q.y + 1e-5) / 6.28318);  // 光の先頭からの遅れ（0〜1 周）
    shape = clamp((w - abs(length(q) - radius + w)) / px + 0.5, 0.0, 1.0) * mix(1.0, 0.12, smoothstep(0.0, 0.8, behind));
  } else {
    // X 字（回らない）
    vec2 l = abs(rot(0.7854) * q);
    shape = clamp(0.5 - max(max(l.x, l.y) - radius, min(l.x, l.y) - w) / px, 0.0, 1.0);
  }
  return shape * SPINNER;
}

// 画面に重ねる枠線、その上下にある斜めストライプの帯、輪と X 字。重ねる濃さを返す
float overlay(vec2 p) {
  float px = 2.0 / min(resolution.x, resolution.y);
  vec2 size = resolution / min(resolution.x, resolution.y) - BORDER_POS;  // 枠線の幅と高さの半分
  vec2 q = abs(p) - size;
  float w = max(BORDER_WIDTH, px) * 0.5;
  float line = clamp((w - abs(max(q.x, q.y))) / px + 0.5, 0.0, 1.0);

  // 外側なら画面の左右の端まで、内側なら枠線の手前まで伸ばす
  bool outside = STRIPE_OUTSIDE > 0.5;
  float y = size.y + (STRIPE_GAP + STRIPE_HEIGHT * 0.5) * (outside ? 1.0 : -1.0);
  vec2 b = abs(vec2(p.x, abs(p.y) - y)) - vec2(size.x + (outside ? BORDER_POS + 1.0 : -STRIPE_GAP), STRIPE_HEIGHT * 0.5);
  float bar = clamp(0.5 - max(b.x, b.y) / px, 0.0, 1.0);
  float u = (p.x + p.y - time * STRIPE_SPEED * sign(p.y)) * 0.7071 / (STRIPE_WIDTH * 2.0);  // 45 度に傾けた座標
  float stripe = clamp((0.25 - abs(fract(u) - 0.5)) * STRIPE_WIDTH * 2.0 / px + 0.5, 0.0, 1.0);
  float spin = max(marker(p, size, false), marker(p, size, true));
  return max(max(line * BORDER, bar * stripe * STRIPE), spin);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 p = (fragCoord * 2.0 - resolution) / min(resolution.x, resolution.y);
  float rnd = hash(fragCoord);

  lightPos = vec3(normalize(resolution) * LIGHT_SIDE, LIGHT_FRONT);
  vec2 cut = cutTime(time);
  float beat = mod(cut.x, 32.0) + 1.0;  // 32 拍で 1 ループ（1〜32）
  // 27・28 拍目は 25・26 拍目の時刻で描き、同じ 2 拍（Cube 1 個 → Cube の空間）を繰り返す
  float sceneTime = time;
  if (beat > 26.5 && beat < 28.5) sceneTime -= 2.0 * 60.0 / BPM;
  cubeRot = rotY(sceneTime * SPIN + 0.6) * rotX(-TILT) * rotZ(-TILT * 0.4);

  // 13・14 拍目（続けて 2 回）と 26・28 拍目: 前へ進む Cube の空間
  bool again = (beat > 12.5 && beat < 14.5) || abs(beat - 26.0) < 0.5 || abs(beat - 28.0) < 0.5;
  // 7 拍目: 画面いっぱいに Cube の空間
  bool field = again || abs(beat - 7.0) < 0.5;
  // 8 拍目: 小さなフレームの中に普段のシーン
  bool framed = abs(beat - 8.0) < 0.5;
  // 26・28 拍目: 画面の中央を境に、片側をもう片側へ鏡のように映す
  bool mirror = MIRROR != 0.0 && (abs(beat - 26.0) < 0.5 || abs(beat - 28.0) < 0.5);
  // 25・27 拍目: 同じ映像を GRID x GRID に並べる
  bool grid = abs(beat - 25.0) < 0.5 || abs(beat - 27.0) < 0.5;
  vec2 frame = resolution / min(resolution.x, resolution.y) * FRAME_SIZE;
  // 細い横線から始まり、勢いよく上下に開く
  float prevHeight = frame.y * frameOpen(cut.y - iTimeDelta);  // 1 つ前のフレームでの高さ
  frame.y *= frameOpen(cut.y);
  bool inFrame = abs(p.x) < frame.x && abs(p.y) < frame.y;

  // Cube の空間はカットの頭から数え、繰り返す拍で手ぶれも同じにする
  float shakeTime = field ? cut.y : sceneTime;
  vec3 col = vec3(0.0);
  if (grid) {
    // 縮小して映すので、1 画素を 2 点に分けて輪郭をなめらかにする
    vec2 o = vec2(0.5) / min(resolution.x, resolution.y);
    viewScale = GRID;
    col = 0.5 * (render(shake(gridCoord(p - o), shakeTime), sceneTime, rnd) + render(shake(gridCoord(p + o), shakeTime), sceneTime, fract(rnd + 0.618034)));
  } else if (!field && !framed) {
    col = render(shake(p, shakeTime), sceneTime, rnd);
  } else if (field || inFrame) {
    // 1 画素を 4 点に分けて輪郭をなめらかにする
    float px = 0.5 / min(resolution.x, resolution.y);
    if (framed) viewScale = 1.0 / FRAME_SIZE;
    for (int i = 0; i < 4; i++) {
      vec2 o = vec2(mod(float(i), 2.0), floor(float(i) * 0.5)) * 2.0 - 1.0;
      vec2 q = (p + o * px) * viewScale;
      if (mirror) q.x = abs(q.x) * MIRROR;
      q = shake(q, shakeTime);
      col += (field ? fieldShot(q, cut.y, again) : render(q, sceneTime, fract(rnd + float(i) * 0.618034))) * 0.25;
    }
  }

  col = col * (2.51 * col + 0.03) / (col * (2.43 * col + 0.59) + 0.14);  // ACES 近似
  col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
  col += (rnd - 0.5) / 255.0;

  if (framed && !inFrame) {
    // うっすらむらのある、ほぼ黒の紫紺
    col = FRAME_BG + (smoothNoise(p * 3.0) + smoothNoise(p * 7.0 + 9.0) - 1.0) * 0.004 + (rnd - 0.5) / 255.0;
  }

  // モーションブラー、Radial Blur、色収差
  // 前のフレーム（iChannel0 に設定した Buffer A）を、中心に向かって少しずつずらして読み、今の画面に混ぜる
  // 並べているときは、マスごとの中心に向かってずらす
  vec2 uv = fragCoord / resolution;
  vec2 center = grid ? (floor(uv * GRID) + 0.5) / GRID : vec2(0.5);
  float r = length(grid ? gridCoord(p) : p) / (framed ? FRAME_SIZE : 1.0);
  float edge = min(r * r / 4.0, 1.0);  // 中心で 0、画面の隅でほぼ 1
  if (framed && !inFrame) {
    // 小さなフレームの外側。フレームの中身がにじみ出ないよう、離れた所（枠線の付近）だけにかける
    vec2 d = abs(uv - 0.5) * 2.0;
    edge = max(d.x, d.y) > FRAME_SIZE * 1.3 ? min(dot(p, p) / 4.0, 1.0) : 0.0;
  }
  vec3 prev = vec3(0.0);
  for (int i = 0; i < 8; i++) {
    float z = 1.0 - RADIAL_BLUR * edge * (float(i) + rnd) / 8.0;
    vec2 c = uv - center;
    prev.r += texture(iChannel0, center + c * z).r;
    prev.g += texture(iChannel0, center + c * (z - CHROMA * edge * 0.5)).g;
    prev.b += texture(iChannel0, center + c * (z - CHROMA * edge)).b;
  }
  // 前のフレームがカットの前なら混ぜない（前のカットの残像を出さないため）
  float blur = iFrame == 0 || cut.y < iTimeDelta * 1.05 ? 0.0 : mix(MOTION_BLUR, max(MOTION_BLUR, EDGE_MIX), edge);
  // フレームが開いて新しく見えた部分にも混ぜない（外側の黒が混ざって縞になるため）
  if (framed && inFrame && abs(p.y) > prevHeight) blur = 0.0;
  // 前のフレームには前回の明滅が掛かっているので、割って戻してから混ぜ、今回の明滅を掛ける
  prev /= 8.0 * flicker(time - iTimeDelta);
  if (blur > 0.0) col = mix(col, prev, blur);
  // 枠線と帯は混ぜたあとに描き、赤を外側、青を内側へ少しずらす。次のフレームからは放射状のブラーも付く
  vec3 line = vec3(overlay(p * (1.0 - BORDER_CHROMA)), overlay(p), overlay(p * (1.0 + BORDER_CHROMA)));
  col = mix(col, vec3(framed ? 0.0 : 1.0), line);  // 8 拍目は背景が明るいので黒
  col *= flicker(time);

#if SHOW_BEAT
  // 画面の隅に付けた黒い枠の中に描く。前のフレームは中心側から読むので、枠の外へはにじまない
  float cell = max(floor(min(resolution.x, resolution.y) / 70.0), 2.0);
  vec2 q = vec2(fragCoord.x - resolution.x, fragCoord.y) / cell + vec2(9.0, -1.0);
  if (q.x > -1.0 && q.y < 6.0) {
    float n = floor(beat + 0.5);
    float tens = floor(n / 10.0 + 0.001);
    float on = digit(q - vec2(4.0, 0.0), n - tens * 10.0);
    if (tens > 0.5) on += digit(q, tens);
    col = vec3(on);
  }
#endif

  // Buffer は浮動小数点なので、範囲外の値や NaN が次のフレームへ残り続けないようにする
  if (any(isnan(col))) col = vec3(0.0);
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
