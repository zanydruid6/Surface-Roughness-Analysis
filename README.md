<p align="center">
  <img src="cover.png" alt="Surface Roughness Analysis cover" width="100%">
</p>

<h1 align="center">Surface Roughness Analysis</h1>

<p align="center">
![Language](https://img.shields.io/badge/Language-MATLAB-orange)
![GitHub stars](https://img.shields.io/github/stars/zanydruid6/Surface-Roughness-Analysis?style=social)
![GitHub forks](https://img.shields.io/github/forks/zanydruid6/Surface-Roughness-Analysis?style=social)
![Last commit](https://img.shields.io/github/last-commit/zanydruid6/Surface-Roughness-Analysis)
</p>

<p align="center">
  <strong>By Hafizur Rahman Chowdhury</strong> &middot; <a href="https://github.com/zanydruid6/Surface-Roughness-Analysis">github.com/zanydruid6/Surface-Roughness-Analysis</a>
</p>

---

## Overview

**RoughnessAnalysisApp**, a MATLAB GUI for analysing surface roughness of 3D pancreatic duct models from segmented NRRD files (`.seg.nrrd`, as produced from 3D Slicer segmentations).

The app extracts the largest connected component, generates a 3D mesh, applies Laplacian smoothing, and computes roughness as deviation from the smoothed reference surface, with results shown across interactive visualisation tabs and exportable to CSV.

## Features

- **Roughness parameters:** Ra, Rq, Rmax, Rt, Rp, Rv, Rsk, and Rku
- **Surface metrics:** area, volume, surface-to-volume ratio, and roughness index
- **Interactive ROI selection:** paint brush, eraser, rectangle, polygon, and circle tools, plus automated roughest / smoothest patch finding and systematic spatial sampling
- **Visualisation tabs:** 3D model, roughness heatmap on a fixed 0 to 25 micrometre colour scale, statistics histogram, roughness profile along the principal axis, and XY / XZ / YZ heightmaps
- **CSV export** of all metrics, with settings saved for reproducibility
- Sparse Laplacian smoothing (8 iterations by default) for efficient processing of large meshes, in physical units from voxel spacing

## Tech Stack

| Area | Tools |
|---|---|
| Language | MATLAB (R2020b or later) |
| Toolboxes | Image Processing Toolbox; Parallel Computing Toolbox optional |
| Input | Segmented `.seg.nrrd` files with labelled regions |
| Key files | `DuctRoughnessApp.m`, `RoughnessAnalysisApp.m` |

## Output Parameters

| Parameter | Description |
|---|---|
| Ra | Arithmetic average roughness (micrometres) |
| Rq | Root mean square roughness (micrometres) |
| Rmax | Maximum roughness peak height (micrometres) |
| Rt | Total roughness, max peak plus max valley (micrometres) |
| Rp / Rv | Maximum peak height / maximum valley depth (micrometres) |
| Rsk / Rku | Skewness / kurtosis of the roughness distribution |
| Area / Vol | Surface area (mm2) / volume (mm3) |
| R index | Roughness index (area increase due to roughness) |

Original project credits: Hafizur Rahman Chowdhury, Tampere University; supervisor Prof. Jari Hyttinen; co-supervisors Aino Reunamo and Reea Ahola; examiners Markus Hannula and Prof. Jari Hyttinen; clinical collaborator Lasse Nieminen (Tampere University Hospital / FIMLAB). Joint project of the Computational Biophysics and Imaging Group at Tampere University and Tampere University Hospital (TAUH).

## How to Run

```bash
git clone https://github.com/zanydruid6/Surface-Roughness-Analysis.git
```

1. Open MATLAB and navigate to the cloned folder.
2. Run the app:

```matlab
DuctRoughnessApp
```

3. Click **+ Add .seg.nrrd File** and select a segmented NRRD file.
4. Check the settings (segment label, fallback voxel size, smoothing iterations, heatmap colour, output folder).
5. Click **Run Full Analysis**, explore the tabs, optionally select and analyse an ROI, then **Save CSV**.

## Repository Contents

- `DuctRoughnessApp.m` - main GUI application
- `RoughnessAnalysisApp.m` - roughness analysis app
- `README.md` - project documentation

## Author

**Hafizur Rahman Chowdhury**
Medical Physics and Biomedical Instrumentation, Tampere University
GitHub: [@zanydruid6](https://github.com/zanydruid6)

## Disclaimer

This project is for educational and research purposes only. It is not a medical device and must not be used for clinical diagnosis, treatment, or patient care decisions. Always validate results with qualified professionals and appropriate clinical tools.
