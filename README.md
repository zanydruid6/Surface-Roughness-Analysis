# RoughnessAnalysisApp - Pancreatic Duct Surface Roughness Analyser

A MATLAB GUI for analysing surface roughness of 3D pancreatic duct models from segmented NRRD files.

## Features

- **3D Surface Visualisation** - Interactive rotatable 3D view of the duct model
- **Roughness Analysis** - Computes standard roughness parameters (Ra, Rq, Rmax, Rt, Rp, Rv, Rsk, Rku)
- **Surface Metrics** - Area, volume, surface-to-volume ratio, and roughness index
- **Interactive ROI Selection** - Multiple tools for selecting regions of interest:
  - Paint brush (adjustable size)
  - Eraser tool
  - Rectangle selection
  - Polygon selection (click points, then Finish Shape)
  - Circle selection
- **Multiple Visualisation Tabs**:
  - 3D Model
  - 3D Heatmap (roughness colour-coded)
  - Statistics histogram
  - Roughness profile along principal axis
  - Heightmaps (XY, XZ, YZ projections)
- **CSV Export** - Save all metrics to a CSV file

## Requirements

- MATLAB R2020b or later
- Image Processing Toolbox
- (Optional) Parallel Computing Toolbox for faster processing

## Installation

1. Clone or download this repository
2. Open MATLAB and navigate to the folder containing `DuctRoughnessApp.m`
3. Run the app:

```matlab
DuctRoughnessApp
```

## Quick Start Guide

### 1. Load Data
- Click **"+ Add .seg.nrrd File"** 
- Select your segmented NRRD file (typically contains labelled regions of the pancreatic duct)

### 2. Configure Settings
| Setting | Description |
|---------|-------------|
| **Segment label** | Which label number in the NRRD to analyse (default: 1) |
| **Voxel size (fallback)** | Voxel dimensions in mm if not present in file (default: 0.018) |
| **Smoothing iterations** | Number of Laplacian smoothing passes (default: 8) |
| **Heatmap colour** | Colour map for the roughness heatmap (jet, turbo, parula, hot, cool) |
| **Output folder** | Where to save CSV results |

### 3. Run Full Analysis
- Click **"▶ Run Full Analysis"** 
- The app will:
  - Read and preprocess the NRRD volume
  - Extract the largest connected component
  - Generate a 3D mesh
  - Apply Laplacian smoothing
  - Compute roughness as deviation from smoothed surface
  - Display results across all tabs

### 4. ROI Analysis (Select Region of Interest)

Click **"◈ Select ROI (4 points)"** to open the ROI selection window.

#### Tools Available:

| Tool | Icon | Usage |
|------|------|-------|
| **Paint** | ● | Click and drag on the surface to paint a selection. Adjust brush size (XS-XL) using the slider. |
| **Eraser** | ✂ | Click and drag to remove from the selection. |
| **Rectangle** | ▭ | Click two opposite corners directly on the surface. |
| **Polygon** | ⬠ | Click multiple points around the region, then press "Finish Shape" to close. |
| **Circle** | ◯ | Click centre, then click a point on the desired edge to set radius. |

After selecting your ROI, press **"✔ Analyse ROI"** - the app will recompute all metrics for the selected region.

### 5. Export Results
- Click **"Save CSV"** to save all metrics to `roughness.csv` in the output folder

## Output Parameters

| Parameter | Description |
|-----------|-------------|
| **Ra** | Arithmetic average roughness (µm) |
| **Rq** | Root mean square roughness (µm) |
| **Rmax** | Maximum roughness peak height (µm) |
| **Rt** | Total roughness (max peak + max valley) (µm) |
| **Rp** | Maximum peak height (µm) |
| **Rv** | Maximum valley depth (µm) |
| **Rsk** | Skewness of roughness distribution |
| **Rku** | Kurtosis of roughness distribution |
| **SV mm⁻¹** | Surface-to-volume ratio |
| **R index** | Roughness index (area increase due to roughness) |
| **Area mm²** | Surface area (mm²) |
| **Vol mm³** | Volume (mm³) |
| **Asm mm²** | Smooth surface area (mm²) |
| **Voxels** | Number of voxels in the segmented region |

## Visualisation Tabs

### 3D Model
- View the extracted 3D surface mesh
- Rotate, pan, and zoom freely

### 3D Heatmap
- Surface colour-coded by roughness
- Higher roughness shown in warmer colours
- ROI selection is highlighted (if active)

### Statistics
- Histogram of roughness distribution
- Shows Ra, Rq, Rmax as reference lines
- Displays Rsk and Rku values

### Profile
- Roughness along the principal axis of the duct
- Shows local Ra and Rq variation
- Global values shown as reference lines

### Heightmaps
- Three orthogonal projections:
  - **XY** - Top-down view (Z depth)
  - **XZ** - Front view (Y depth)
  - **YZ** - Side view (X depth)
- Height encoded by colour

## File Format

The app expects `.seg.nrrd` files (NRRD format with segmentation labels). The file should contain a 3D volume where different labels represent different anatomical structures. The specified segment label is extracted and analysed.

## Notes

- The app uses sparse Laplacian smoothing for efficient processing of large meshes
- All calculations are performed in physical units (mm) based on voxel spacings
- ROI selection tools work on the visible surface only - they cannot select hidden/back-facing triangles
- The "Eraser" tool only removes faces that were previously added with the Paint tool (or other ROI tools) - it does not erase from the underlying mesh

## Troubleshooting

| Issue | Solution |
|-------|----------|
| "Label not found" | Check available labels in the NRRD file and adjust the Segment label setting |
| ROI selection too small | Select a wider area; minimum 4 triangles required |
| No file loaded | Click "+ Add .seg.nrrd File" to select a file |
| Slow processing | Reduce smoothing iterations or check voxel size |

## Authors

- **Hafizur Rahman Chowdhury** - Tampere University
- **Supervisor:** Aino Reunamo

## License

This software is provided for research purposes. Please cite appropriately if used in publications.
