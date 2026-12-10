# Study notes

## Retrofit deck spring location (open issue)

**Status:** kept as is (decision 2026-12-09); flagged for future study.

### What the code does
In the retrofit beam model (`plaut_beam_solve` in `src/RoofHugger.jl`, previously `thin_walled_beam_interface`
with ThinWalledBeam), the two deck lateral springs are combined into one spring at the shear center, and their
offsets are added to the rotational stiffness:

    kx    = kx_existing + kx_new
    ay_kx = 0                                   (spring at the shear center)
    kϕ    = kϕ_existing + kϕ_new + ay_kx_existing·kx_existing + ay_kx_new·kx_new

- Existing deck spring is actually at the purlin top: ay_kx_existing = h − ys.
- New deck spring is actually at the RoofHugger top: ay_kx_new = depth − ys.
- Introduced by Cris Moen, 2022-04-28, commit `94e2078` ("remove StructuresKit"), v0.1.0. Before that (first
  draft, 2021-07-01) the two springs were passed separately with their own heights via StructuresKit.
- The existing roof (PurlinLine) is not affected: its deck spring is at the top of the purlin top flange,
  where the deck is.

### Why it is approximate
A lateral spring at height a resists u + a·ϕ, with energy ½·kx·(u + a·ϕ)² = ½·kx·(u² + 2a·u·ϕ + a²·ϕ²).
The code keeps ½·kx·u² and adds kx·a to kϕ, so:
1. The u–ϕ coupling term (2a·u·ϕ) is dropped: lateral movement and twist are restrained independently, so the
   section cannot rotate about the deck line. The model is too stiff in twist.
2. kx·a has the wrong units for a rotational stiffness; moving the spring gives kx·a².

### Effect (Z8x2.5, Model C 4.5 16g, PBR 22 ga existing deck, Vertical Rib SS 24 ga new deck)
Example values: kx_existing = 7.74, ay_kx_existing = 2.50 in; kx_new = 0.002, ay_kx_new = 4.75 in;
kϕ_existing + kϕ_new = 1.07 → kϕ used ≈ 20.4.

Both rows: PlautBeamElement 0.6, per-segment sections, moment coupling on. Allowable pressure in psf.

| Case | Current method | Exact springs | Difference |
|---|---|---|---|
| 1-span, gravity | 16.94 | 16.88 | 0.3% |
| 1-span, uplift | −15.20 | −15.15 | 0.3% |
| 3-span lapped, gravity | 26.28 | 25.08 | 4.8% |
| 3-span lapped, uplift | −28.76 | −29.73 | 3.4% |
| Max twist ϕ (rad) | ≈ 0.001 | ≈ 0.012–0.021 | ~10–20× |

Twist is underestimated by roughly an order of magnitude; allowable pressure differs by up to about 5%
(current method unconservative for gravity in the 3-span lapped case).

### Exact alternative (not used)
PlautBeamElement 0.6 (local) takes one lateral spring per element at its own height `Restraint(; kx, kϕ, ay_kx)`.
The two decks combine exactly into one spring:

    kx    = kx_existing + kx_new
    ay_kx = (kx_existing·ay_kx_existing + kx_new·ay_kx_new) / kx
    kϕ    = kϕ_existing + kϕ_new + kx_existing·ay_kx_existing² + kx_new·ay_kx_new² − kx·ay_kx²

since Σ kxᵢ (u + aᵢ ϕ)² = kx (u + ay_kx ϕ)² + (Σ kxᵢ aᵢ² − kx ay_kx²) ϕ².

### To study
- Whether the stiffer twist response is intended (e.g. calibrated to tests) or an oversight.
- Effect on torsion/bimoment demand and the free flange model across more spans, laps and deck types.
