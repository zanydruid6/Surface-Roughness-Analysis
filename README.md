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

Here are the updated features broken down into **separate tables** for better readability in your GitHub README:

---

## Updated Features

### 1. Automated ROI Tools

| Feature | Description |
|---------|-------------|
| **Roughest Patch** | Automatically finds the patch with the highest mean deviation |
| **Smoothest Patch** | Automatically finds the patch with the lowest mean deviation |
| **Systematic Spatial Sampling** | Distributes multiple ROIs across the surface for reproducibility checks |
| **3D Surface Distance Measurement** | Tool size stays constant regardless of zoom or viewing angle |

---

### 2. ROI Interaction

| Feature | Description |
|---------|-------------|
| **Persistent Selection** | Selections are retained between operations for easy refinement |
| **Vertex Count Display** | Shows the number of vertices in the current selection |
| **Heatmap of Selection** | Restricts roughness colouring to only the selected region |
| **Show Full Mesh** | Restores the full surface view |
| **Analyse ROI** | Computes all seven roughness parameters for the selected region only |

---

### 3. Visualisation Improvements

| Feature | Description |
|---------|-------------|
| **Fixed 0–25 µm Colour Scale** | All roughness heatmaps use the same scale for consistent cross-specimen comparison |
| **White Background** | Statistical and profile plots use white background with black axis text |
| **Consistent Figure Export** | Figures exported at fixed pixel dimension independent of screen size |

---

### 4. Surface Metrics

| Feature | Description |
|---------|-------------|
| **Surface Area in mm²** | Proper voxel conversion using (0.0056419)² |
| **Two Independent Volume Estimates** | Volume via label map and closed surface integration |
| **Laplacian Smoothing** | 8 iterations empirically selected for optimal reference surface |

---

### 5. Export

| Feature | Description |
|---------|-------------|
| **CSV Export** | All metrics saved to CSV file with one click |
| **Reproducible Parameters** | All settings saved for consistency across sessions |

---

### 6. Core Roughness Parameters

| Parameter | Description |
|-----------|-------------|
| **Ra** | Arithmetic average roughness (µm) |
| **Rq** | Root mean square roughness (µm) |
| **Rmax** | Maximum roughness (peak-to-valley) (µm) |
| **Rt** | Total roughness (max peak + max valley) (µm) |
| **Rp** | Maximum peak height (µm) |
| **Rv** | Maximum valley depth (µm) |
| **Rsk** | Skewness of roughness distribution |
| **Rku** | Kurtosis of roughness distribution |
| **SV (mm⁻¹)** | Surface-to-volume ratio |
| **R Index** | Roughness index (area increase due to roughness) |
| **Area (mm²)** | Surface area |
| **Vol (mm³)** | Volume |
| **Asm (mm²)** | Smooth surface area |
| **Voxels** | Number of voxels in the segmented region |

---

### 7. Visualisation Tabs

| Tab | Description |
|-----|-------------|
| **3D Model** | View the extracted 3D surface mesh with full rotation, pan, and zoom |
| **3D Heatmap** | Surface colour-coded by roughness on a fixed 0–25 µm scale |
| **Statistics** | Histogram of roughness distribution with Ra, Rq, Rmax reference lines |
| **Profile** | Roughness along principal duct axis showing local Ra and Rq variation |
| **Heightmaps** | Orthogonal depth projections (XY, XZ, YZ) with height encoded by colour |

---

### 8. ROI Selection Tools

| Tool | Icon | Usage |
|------|------|-------|
| **Paint** | ● | Click and drag on the surface (adjustable brush size XS-XL) |
| **Eraser** | ✂ | Click and drag to remove from selection |
| **Rectangle** | ▭ | Click two opposite corners directly on the surface |
| **Polygon** | ⬠ | Click multiple points, then press "Finish Shape" to close |
| **Circle** | ◯ | Click centre, then click a point on the desired edge to set radius |

---

### 9. Troubleshooting

| Issue | Solution |
|-------|----------|
| "Label not found" | Check available labels in the NRRD file and adjust the Segment label setting |
| ROI selection too small | Select a wider area; minimum 4 triangles required |
| No file loaded | Click "+ Add .seg.nrrd File" to select a file |
| Slow processing | Reduce smoothing iterations or check voxel size |


## Authors

Hafizur Rahman Chowdhury — Tampere University
Supervisor: Prof. Jari Hyttinen
Co-Supervisors: Aino Reunamo, Reea Ahola
Examiners: Markus Hannula, Prof. Jari Hyttinen
Clinical Collaborator: Lasse Nieminen (Tampere University Hospital / FIMLAB)

This work was carried out as a joint project between the Computational Biophysics and Imaging Group at Tampere University and Tampere University Hospital (TAUH).

## License

This software is provided for research purposes. Please cite appropriately if used in publications.
