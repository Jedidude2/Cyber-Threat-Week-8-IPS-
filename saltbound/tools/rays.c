// Follows rays through a pile of triangles, for working out light. tools/make_wreck.py compiles and uses it.
#include <math.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float lo[3], hi[3]; int first, count, right; } Box;
typedef struct { Box *box; int *order; float *tri; int boxes, n; } Pile;

static void fit(Pile *p, const float *b, Box *q) {
	for (int a = 0; a < 3; a++) { q->lo[a] = 1e30f; q->hi[a] = -1e30f; }
	for (int i = q->first; i < q->first + q->count; i++) {
		const float *t = b + 6 * p->order[i];
		for (int a = 0; a < 3; a++) {
			if (t[a] < q->lo[a]) q->lo[a] = t[a];
			if (t[a + 3] > q->hi[a]) q->hi[a] = t[a + 3];
		}
	}
}

static void split(Pile *p, const float *b, int me) {
	Box *q = p->box + me;
	fit(p, b, q);
	if (q->count <= 4) return;
	// try cuts along every axis and take the cheapest
	enum { BINS = 16 };
	int best_axis = -1, best_cut = 0; float best = 1e30f, from = 0, wide = 0;
	for (int a = 0; a < 3; a++) {
		float lo = 1e30f, hi = -1e30f;
		for (int i = q->first; i < q->first + q->count; i++) {
			const float *t = b + 6 * p->order[i]; float c = t[a] + t[a + 3];
			if (c < lo) lo = c; if (c > hi) hi = c;
		}
		if (hi - lo < 1e-6f) continue;
		int n[BINS] = {0}; float l[BINS][3], h[BINS][3];
		for (int k = 0; k < BINS; k++) for (int x = 0; x < 3; x++) { l[k][x] = 1e30f; h[k][x] = -1e30f; }
		for (int i = q->first; i < q->first + q->count; i++) {
			const float *t = b + 6 * p->order[i];
			int k = (int)((t[a] + t[a + 3] - lo) / (hi - lo) * BINS); if (k >= BINS) k = BINS - 1;
			n[k]++;
			for (int x = 0; x < 3; x++) { if (t[x] < l[k][x]) l[k][x] = t[x]; if (t[x + 3] > h[k][x]) h[k][x] = t[x + 3]; }
		}
		for (int cut = 1; cut < BINS; cut++) {
			float cost = 0;
			for (int side = 0; side < 2; side++) {
				float u[3] = {1e30f, 1e30f, 1e30f}, v[3] = {-1e30f, -1e30f, -1e30f}; int m = 0;
				for (int k = side ? cut : 0; k < (side ? BINS : cut); k++) {
					m += n[k];
					for (int x = 0; x < 3; x++) { if (l[k][x] < u[x]) u[x] = l[k][x]; if (h[k][x] > v[x]) v[x] = h[k][x]; }
				}
				if (!m) { cost = 1e30f; break; }
				float x = v[0] - u[0], y = v[1] - u[1], z = v[2] - u[2];
				cost += m * (x * y + y * z + z * x);
			}
			if (cost < best) { best = cost; best_axis = a; best_cut = cut; from = lo; wide = hi - lo; }
		}
	}
	if (best_axis < 0) return;
	int i = q->first, j = q->first + q->count - 1;
	while (i <= j) {
		const float *t = b + 6 * p->order[i];
		int k = (int)((t[best_axis] + t[best_axis + 3] - from) / wide * BINS); if (k >= BINS) k = BINS - 1;
		if (k < best_cut) i++; else { int s = p->order[i]; p->order[i] = p->order[j]; p->order[j] = s; j--; }
	}
	int n = i - q->first;
	if (n == 0 || n == q->count) return;
	int first = q->first, count = q->count;
	int left = p->boxes; p->boxes += 2;
	p->box[left].first = first; p->box[left].count = n;
	p->box[left + 1].first = first + n; p->box[left + 1].count = count - n;
	p->box[me].count = 0; p->box[me].right = left;
	split(p, b, left); split(p, b, left + 1);
}

void *pile_make(const float *tri, int n) {
	Pile *p = calloc(1, sizeof(Pile));
	p->n = n; p->order = malloc(sizeof(int) * n); p->tri = malloc(sizeof(float) * 9 * n); p->box = calloc(2 * n + 2, sizeof(Box));
	float *b = malloc(sizeof(float) * 6 * n);
	for (int i = 0; i < n; i++) {
		p->order[i] = i;
		for (int a = 0; a < 3; a++) {
			float x = tri[9 * i + a], y = tri[9 * i + 3 + a], z = tri[9 * i + 6 + a];
			b[6 * i + a] = fminf(x, fminf(y, z)); b[6 * i + 3 + a] = fmaxf(x, fmaxf(y, z));
		}
	}
	p->boxes = 1; p->box[0].first = 0; p->box[0].count = n;
	split(p, b, 0);
	for (int i = 0; i < n; i++) memcpy(p->tri + 9 * i, tri + 9 * p->order[i], sizeof(float) * 9);
	free(b);
	return p;
}

void pile_free(void *q) { Pile *p = q; free(p->box); free(p->order); free(p->tri); free(p); }

static int one(const Pile *p, const float *o, const float *d, float reach, int any) {
	int stack[96], top = 0, hit = -1; float inv[3];
	for (int a = 0; a < 3; a++) inv[a] = 1.0f / (fabsf(d[a]) < 1e-9f ? (d[a] < 0 ? -1e-9f : 1e-9f) : d[a]);
	stack[top++] = 0;
	while (top) {
		const Box *q = p->box + stack[--top];
		float t0 = 0, t1 = reach;
		for (int a = 0; a < 3; a++) {
			float x = (q->lo[a] - o[a]) * inv[a], y = (q->hi[a] - o[a]) * inv[a];
			if (x > y) { float s = x; x = y; y = s; }
			if (x > t0) t0 = x; if (y < t1) t1 = y;
		}
		if (t0 > t1) continue;
		if (!q->count) {
			const Box *l = p->box + q->right; // the nearer one is looked at first
			float a = 0, b = 0;
			for (int x = 0; x < 3; x++) { a += (l[0].lo[x] + l[0].hi[x]) * d[x]; b += (l[1].lo[x] + l[1].hi[x]) * d[x]; }
			stack[top++] = q->right + (a < b); stack[top++] = q->right + !(a < b);
			continue;
		}
		for (int i = q->first; i < q->first + q->count; i++) {
			const float *t = p->tri + 9 * i;
			float e[3], f[3], h[3], s[3], c[3];
			for (int a = 0; a < 3; a++) { e[a] = t[3 + a] - t[a]; f[a] = t[6 + a] - t[a]; s[a] = o[a] - t[a]; }
			h[0] = d[1] * f[2] - d[2] * f[1]; h[1] = d[2] * f[0] - d[0] * f[2]; h[2] = d[0] * f[1] - d[1] * f[0];
			float det = e[0] * h[0] + e[1] * h[1] + e[2] * h[2];
			if (fabsf(det) < 1e-12f) continue;
			float u = (s[0] * h[0] + s[1] * h[1] + s[2] * h[2]) / det;
			if (u < 0 || u > 1) continue;
			c[0] = s[1] * e[2] - s[2] * e[1]; c[1] = s[2] * e[0] - s[0] * e[2]; c[2] = s[0] * e[1] - s[1] * e[0];
			float v = (d[0] * c[0] + d[1] * c[1] + d[2] * c[2]) / det;
			if (v < 0 || u + v > 1) continue;
			float w = (f[0] * c[0] + f[1] * c[1] + f[2] * c[2]) / det;
			if (w > 1e-5f && w < reach) { reach = w; hit = p->order[i]; if (any) return hit; }
		}
	}
	return hit;
}

// The nearest triangle each ray hits, or -1. reach is one number for each ray.
void pile_trace(const void *p, const float *o, const float *d, const float *reach, int n, int any, int *hit) {
	for (int i = 0; i < n; i++) hit[i] = one(p, o + 3 * i, d + 3 * i, reach[i], any);
}
