#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <thread>
#include <vector>

using namespace std;
struct V {
  float x = 0, y = 0, z = 0;
  V operator+(V a) const { return {x + a.x, y + a.y, z + a.z}; }
  V operator-(V a) const { return {x - a.x, y - a.y, z - a.z}; }
  V operator*(float t) const { return {x * t, y * t, z * t}; }
  float dot(V a) const { return x * a.x + y * a.y + z * a.z; }
  V cross(V a) const { return {y * a.z - z * a.y, z * a.x - x * a.z, x * a.y - y * a.x}; }
  V norm() const { return *this * (1.f / sqrtf(dot(*this) + 1e-17f)); }
};
float sat(float v) { return min(1.f, max(v, 0.f)); }
void load(FILE *f, void *data, size_t n) {
  if (!f || fread(data, 1, n, f) != n)
    abort();
}
int W, H;
struct Camera {
  float degrees, elevation, span, cx, cy, cz;
};
struct Mesh {
  vector<int> F;
  vector<V> C;
  int N, T;
  string dir;
  void init(string path) {
    dir = path;
    auto f = fopen((dir + "/base.bin").c_str(), "rb");
    load(f, &N, 4);
    load(f, &T, 4);
    F.resize(T * 3);
    C.resize(N);
    load(f, F.data(), 12 * T);
    load(f, C.data(), 12 * N);
    fclose(f);
  }
  void draw(int frame, Camera cam, unsigned char *out, int stride) {
    char file[512];
    snprintf(file, sizeof(file), "%s/%03d.bin", dir.c_str(), frame);
    vector<V> P(N), Normal(N);
    auto f = fopen(file, "rb");
    load(f, P.data(), 12 * N);
    fclose(f);
    vector<float> Z(W * H, -1.e6f);
    vector<V> nrm(W * H), col(W * H);
    bool cutaway = cam.degrees > 90 && dir.find("lateral-raise") != string::npos;
    vector<float> deep(cutaway ? W * H : 0, -1.e6f);
    float a = cam.degrees * M_PI / 180.f, up = cam.elevation * M_PI / 180.f, sc = H / cam.span;
    V R = {cosf(a), 0, -sinf(a)}, B = {sinf(a) * cosf(up), sinf(up), cosf(a) * cosf(up)}, U = B.cross(R),
      O = {cam.cx, cam.cy, cam.cz};
    int w = W / 2, h = H / 2;
    vector<float> sh(w * h), sh2(w * h);
    auto shadow = [&](int x, int y, float dh, float wt) {
      if (x >= 0 && x < w && y >= 0 && y < h)
        sh[y * w + x] += wt * expf(-max(dh, 0.f) * 48);
    };
    for (int t = 0; t < T; t++) {
      int i = F[t * 3], j = F[t * 3 + 1], k = F[t * 3 + 2];
      auto n = (P[j] - P[i]).cross(P[k] - P[i]);
      n = n * (1.f / sqrtf(sqrtf(n.dot(n) + 1e-20f)));
      Normal[i] = Normal[i] + n;
      Normal[j] = Normal[j] + n;
      Normal[k] = Normal[k] + n;
    }
    for (int i = 0; i < N; i++)
      Normal[i] = Normal[i].norm();
    vector<V> avg(N);
    vector<int> cnt(N);
    for (int t = 0; t < T; t++) {
      for (int k = 0; k < 3; k++) {
        int i = F[3 * t + k], j = F[3 * t + (k + 1) % 3];
        if (Normal[i].dot(Normal[j]) > .58f) {
          avg[i] = avg[i] + Normal[j];
          cnt[i]++;
        }
      }
    }
    for (int i = 0; i < N; i++) {
      if (cnt[i])
        Normal[i] = (Normal[i] * .50f + avg[i] * (.50f / cnt[i])).norm();
      V p = P[i] - O, q = Normal[i].norm();
      float x = p.dot(R) * sc + W * .5f, y = H * .5f - p.dot(U) * sc;
      if (P[i].y < .24f)
        shadow(int(.5f * (x + .17f * sc * P[i].y)), int(.5f * (y + cosf(up) * sc * P[i].y)), P[i].y,
               1.0f);
      P[i] = {x, y, p.dot(B) * sc};
      Normal[i] = {q.dot(R), q.dot(U), q.dot(B)};
    }
    for (int t = 0; t < T; t++) {
      int i = F[3 * t], j = F[3 * t + 1], k = F[3 * t + 2];
      V A = P[i], B = P[j], D = P[k];
      float u = B.x - A.x, v = B.y - A.y, s = D.x - A.x, w = D.y - A.y, det = u * w - v * s;
      if (fabs(det) < 1.e-5f)
        continue;
      bool aux = cutaway && fabs(C[i].x - .995f) < .001f && fabs(C[i].y - .389f) < .001f;
      int x0 = max(0, (int)ceilf(min({A.x, B.x, D.x}))),
          x1 = min(W - 1, (int)floorf(max({A.x, B.x, D.x})));
      int y0 = max(0, (int)ceilf(min({A.y, B.y, D.y}))),
          y1 = min(H - 1, (int)floorf(max({A.y, B.y, D.y})));
      if (x1 < x0 || y1 < y0)
        continue;
      float id = 1.f / det;
      for (int y = y0; y <= y1; y++)
        for (int x = x0; x <= x1; x++) {
          float q = ((x - A.x) * w - (y - A.y) * s) * id, r = ((y - A.y) * u - (x - A.x) * v) * id,
                p = 1 - q - r;
          if (q < -.00003f || r < -.00003f || p < -.00003f)
            continue;
          int l = y * W + x;
          float dep = A.z * p + B.z * q + D.z * r;
          if (aux)
            deep[l] = max(deep[l], dep);
          if (dep < Z[l])
            continue;
          Z[l] = dep;
          nrm[l] = (Normal[i] * p + Normal[j] * q + Normal[k] * r).norm();
          col[l] = (C[i] * p + C[j] * q + C[k] * r);
        }
    }
    int bx = max(5, int(.033f * sc)), by = max(4, int(.009f * sc));
    for (int it = 0; it < 3; it++) {
      for (int y = 0; y < h; y++) {
        float acc = 0;
        for (int x = 0; x < w + bx; x++) {
          if (x < w)
            acc += sh[x + y * w];
          if (x > 2 * bx)
            acc -= sh[x - 2 * bx - 1 + y * w];
          if (x >= bx)
            sh2[x - bx + y * w] = acc / (bx * 2 + 1);
        }
      }
      for (int x = 0; x < w; x++) {
        float acc = 0;
        for (int y = 0; y < h + by; y++) {
          if (y < h)
            acc += sh2[x + y * w];
          if (y > 2 * by)
            acc -= sh2[x + (y - 2 * by - 1) * w];
          if (y >= by)
            sh[x + (y - by) * w] = acc / (by * 2 + 1);
        }
      }
    }
    const V key = V{-.66, .85, .71}.norm(), fill = V{.82, .12, .51}.norm(),
            rim = V{.71, .76, -.53}.norm(), halfway = (key + V{0, 0, 1}).norm();
    const int samples = 28;
    int delta[samples], ox[samples], oy[samples];
    float d2[samples];
    for (int t = 0; t < samples; t++) {
      float angle = t * 2.399963f,
            rad = 3.0f + min(.040f * sc, 75.f) * powf(t / float(samples - 1), 1.55f);
      ox[t] = roundf(rad * cosf(angle));
      oy[t] = roundf(rad * sinf(angle));
      delta[t] = ox[t] + oy[t] * W;
      d2[t] = ox[t] * ox[t] + oy[t] * oy[t] + .03f;
    }
    for (int y = 0; y < H; y += 2)
      for (int x = 0; x < W; x += 2) {
        int j = y / 2 * w + x / 2;
        float diffuseShadow = .199f * max(0.f, sh[j]) / (.101f + max(.0f, sh[j]));
        float bg = .99f - .03f * y / H - diffuseShadow;
        V white = {bg * .985f, bg * .99f, bg}, rgb = {0, 0, 0};
        for (int k : {0, 1, W, W + 1}) {
          int i = y * W + x + k;
          if (Z[i] < -100000) {
            rgb = rgb + white;
            continue;
          }
          V n = nrm[i], b = col[i];
          // Orthographic depth values are in pixels. A short, smoothly decaying
          // path through the cuff reveals the underlying gold muscle. Preserve
          // the foreground contours, primary deltoid, head and the far shoulder.
          if (cutaway && deep[i] > -1.e5f && b.x < .72f && b.y > .31f) {
            float distance = (Z[i] - deep[i]) / sc;
            float amount = .89f * sat((.064f - distance) / .026f);
            b = b * (1.f - amount) + V{1.0f, .426f, .035f} * amount;
          }
          float occ = 0;
          {
            for (int t = 0; t < samples; t++) {
              if (y + oy[t] < 0 || y + oy[t] >= H - 1 || x + ox[t] < 0 || x + ox[t] >= W - 1)
                continue;
              float d = Z[i + delta[t]] - Z[i];
              if (fabs(d) > sc * .109f)
                continue;
              float nd = ox[t] * n.x - oy[t] * n.y + n.z * d;
              occ += sat((nd - .38f) / sqrtf(d2[t] + d * d)) * sat(1.f - fabsf(d) / (.109f * sc));
            }
          }
          float ao = 1.f / (1.f + .154f * occ);
          float kd = .245f + 1.08f * sat(n.dot(key)) + .34f * sat(n.dot(fill)) + .55f * sat(n.dot(rim)) +
                     .07f * sat(n.z);
          float spec = .083f * powf(sat(n.dot(halfway)), 26.f) + .36f * powf(sat(n.dot(rim)), 4.f) +
                       .054f * powf(1.f - sat(n.z), 3.f);
          if (b.y < .08f && b.x < .16f)
            spec *= .49f;
          V lit = (b * kd + V{spec, spec, spec * 1.05f}) * ao;
          auto tone = [](float v) { return sqrtf(sat(1.16f * v / (.855f + v * .399f))); };
          rgb = rgb + V{tone(lit.x), tone(lit.y), tone(lit.z)};
        }
        auto dest = out + (y / 2) * stride + 3 * (x / 2);
        dest[0] = rgb.x * 63.75f + .49f;
        dest[1] = rgb.y * 63.75f + .49f;
        dest[2] = rgb.z * 63.75f + .49f;
      }
  }
};
int main(int argc, char **argv) {
  string move = argv[1];
  W = atoi(argv[2]) * 2;
  H = atoi(argv[3]) * 2;
  Mesh a, b;
  a.init("mesh/" + move + "-male");
  b.init("mesh/" + move + "-female");
  struct Job {
    int i;
    Camera a, b;
  };
  vector<Job> jobs;
  Job j;
  while (scanf("%d %f %f %f %f %f %f %f %f %f %f %f %f", &j.i, &j.a.degrees, &j.a.elevation, &j.a.span,
               &j.a.cx, &j.a.cy, &j.a.cz, &j.b.degrees, &j.b.elevation, &j.b.span, &j.b.cx, &j.b.cy,
               &j.b.cz) == 13)
    jobs.push_back(j);
  int batch = atoi(argv[4]);
  vector<vector<unsigned char>> buf(batch, vector<unsigned char>(W * H / 2 * 3));
  for (int i = 0; i < (int)jobs.size(); i += batch) {
    vector<thread> pool;
    int n = min(batch, (int)jobs.size() - i);
    for (int t = 0; t < n; t++)
      pool.emplace_back([&, t]() {
        auto j = jobs[t + i];
        a.draw(j.i, j.a, buf[t].data(), 3 * W);
        b.draw(j.i, j.b, buf[t].data() + 3 * W / 2, 3 * W);
      });
    for (auto &th : pool)
      th.join();
    for (int t = 0; t < n; t++)
      fwrite(buf[t].data(), 1, buf[t].size(), stdout);
  }
}
