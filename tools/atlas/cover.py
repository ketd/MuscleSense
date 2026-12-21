import numpy as np
import trimesh
from scipy import ndimage as ndi
from skimage.measure import marching_cubes


def shell(v, f, step, r, blur):
    v, f = trimesh.remesh.subdivide_to_size(v, f, max_edge=step * 1.4, max_iter=8)
    pmin = v.min(0) - r * 3
    dims = np.ceil((v.max(0) - pmin + r * 3.0) / step).astype(int)
    vol = np.zeros(dims, bool)
    vol[tuple(np.round((v - pmin) / step).astype(int).T)] = True
    dist = ndi.distance_transform_edt(~vol) * step
    # Vary the thickness of the outer film between wrist, palm, and fingers.
    vox = ndi.binary_fill_holes(dist < r)
    labels, _ = ndi.label(vox)
    mask = labels == 1 + np.argmax(np.bincount(labels.flatten())[1:])
    field = ndi.gaussian_filter(mask.astype(np.float32), blur / step, mode="constant")
    points, faces, _, _ = marching_cubes(
        field, 0.50, gradient_direction="ascent", allow_degenerate=False
    )
    p = points.astype(float) * step + pmin
    t = trimesh.Trimesh(p, faces, process=False)
    if t.volume < 0:
        t.invert()
    trimesh.smoothing.filter_taubin(t, lamb=0.54, nu=0.56, iterations=8)
    return np.array(t.vertices), np.array(t.faces, dtype=np.int32)


class Cover:
    def __init__(self, a, *, compact=False, plant_feet=True):
        self.plant_feet = plant_feet
        self.contact = (
            {
                "foot": getattr(a.action, "foot_level", None),
                "hand": getattr(a.action, "hand_level", None),
            }
            if hasattr(a, "action")
            else {}
        )
        b = a.b
        u = b.v[:, 1] / a.rig.scale
        x = np.abs(b.v[:, 0])
        source = a.pose(0)
        self.wrap = []
        masks = []
        for limb in ["hand", "foot"]:
            if limb == "foot" and a.exercise == "curl" and not compact:
                continue
            if limb == "hand":
                group = (x > 0.193) & (u > 0.64) & (u < 0.909)
                anchor = group & (u < 0.85)
                remove = group & (u < 0.88)
            else:
                group = u < 0.129
                anchor = u < 0.074
                remove = u < 0.112
            masks.append(remove[b.f].all(1))
            for sign in [1, -1]:
                idx = np.where(group & (b.v[:, 0] * sign > 0))[0]
                femap = np.full(len(u), -1, dtype=int)
                femap[idx] = np.arange(len(idx))
                faces = femap[b.f]
                faces = faces[(faces >= 0).all(1)]
                if limb == "hand":
                    vrt, f = shell(source[idx], faces, 0.0029, 0.0066, 0.0038)
                else:
                    vrt, f = shell(source[idx], faces, 0.0038, 0.0105, 0.0069)
                # Keep a gently flattened contact area without changing the joint position.
                if compact:
                    import fast_simplification

                    vrt, f = fast_simplification.simplify(vrt, f, target_count=2600)
                if self.contact.get(limb) is not None:
                    level = self.contact[limb]
                    y = vrt[:, 1] - level
                    vrt[:, 1] = level + 0.5 * (y + np.sqrt(y * y + 1.1e-5))
                elif (limb == "foot" and plant_feet) or a.exercise == "push_up":
                    y = vrt[:, 1]
                    vrt[:, 1] = 0.5 * (y + np.sqrt(y * y + 1.1e-5))
                hot = idx[anchor[idx]]
                base = source[hot].mean(0)
                self.wrap.append((hot, base, source[hot] - base, vrt - base, f, limb, sign))
        mask = np.any(np.array(masks), 0)
        body_part = b.f[b.v[b.f, 1].mean(1) < a.rig.cut]
        outfaces = [b.f[(b.v[b.f, 1].mean(1) < a.rig.cut) & (~mask)], a.faces[len(body_part) :]]
        count = len(a.colors)
        for hot, base, orig, vrt, f, limb, sign in self.wrap:
            outfaces.append(f + count)
            count += len(vrt)
        self.faces = np.concatenate(outfaces)
        self.colors = np.vstack((a.colors, np.tile([0.308, 0.363, 0.425], (count - len(a.colors), 1))))
        self.grounded = a.exercise == "push_up"

    def pose(self, morph):
        out = [morph]
        for hot, base, orig, vrt, f, limb, sign in self.wrap:
            goal = morph[hot]
            center = goal.mean(0)
            U, _, Vt = np.linalg.svd(orig.T @ (goal - center))
            R = U @ Vt
            if np.linalg.det(R) < 0:
                U[:, 2] *= -1
                R = U @ Vt
            moved = vrt @ R + center
            if self.contact.get(limb) is not None:
                if limb == "hand":
                    moved = vrt + base
                moved[:, 1] += self.contact[limb] - moved[:, 1].min()
            elif (limb == "foot" and self.plant_feet) or self.grounded:
                if self.grounded and limb == "hand":
                    moved = vrt + base
                moved[:, 1] -= moved[:, 1].min()
            out.append(moved)
        return np.vstack(out)
