# Droplet Evaporation, Internal Circulation, and Outer Flow Analysis

An experimental study of how single droplets of **n-octane**, **methanol**, and **water** evaporate while swirling internally and moving the surrounding air inside a closed chamber. High-speed videos were analyzed using custom MATLAB scripts to measure droplet shrinkage and fluid flow speeds.

## Project Overview
- **Fluids Tested:** n-Octane (C<sub>8</sub>H<sub>18</sub>), Methanol (CH<sub>3</sub>OH), and Water (H<sub>2</sub>O)
- **Setup:** Single droplet hung from a 2.7 mm stainless-steel needle inside a sealed acrylic chamber, recorded at 24 fps (40.015 ms exposure) using a telecentric lens
- **Imaging Methods:**
  - **LED Backlighting:** Measures pure droplet diameter shrinkage over time (D<sup>2</sup>-law)
  - **655 nm Laser Sheet:** Tracks micron-sized aluminum particles inside the droplet (internal circulation, V<sub>ic</sub>) and settled incense smoke outside the droplet (outer airflow, V<sub>outer</sub>)

## Files in This Repository
- `Scaling.m` & `scaling_factor.mat` — Calibrates pixels to millimeters using the 2.7 mm needle (0.0021094 cm/px)
- `dia_calc.m` — Finds the droplet boundary from backlit frames and calculates the evaporation rate constant (K)
- `track_internalcirculation_videofiles.m` — Tracks aluminum particle streaks inside the droplet to measure internal circulation speed (V<sub>ic</sub>)
- `int_cir_plots_table.m` — Plots internal velocity vs. time across trials and exports a summary table
- `track_outerflow_videofiles.m` — Tracks smoke streaks around the droplet to measure outer airflow speed (V<sub>outer</sub>)
- `plot_outerflow_summary.m` — Plots outer velocity vs. time across trials and exports a summary table
- `Project_Overview.pdf` — Summary slides covering the experimental setup, methodology, and results

## Summary of Results

| Fluid | Evaporation Rate, K (mm<sup>2</sup>/min) | Internal Circulation, V<sub>ic</sub> (mm/s) | Outer Flow, V<sub>outer</sub> (mm/s) | Main Takeaway |
| :--- | :---: | :---: | :---: | :--- |
| **n-Octane** | 2.87 ± 0.29 | 37.55 ± 34.41 | 10.18 ± 3.33 | Weak intermolecular bonds and strong internal swirl drive the fastest evaporation; heavy vapor settles slowly outside |
| **Methanol** | 1.17 ± 0.47 | 24.61 ± 24.60 | 24.40 ± 12.33 | High vapor pressure (16.9 kPa) and surface shear create the strongest outer airflow |
| **Water** | 0.49 ± 0.37 | 9.60 ± 1.13 | 12.20 ± 1.72 | Strong hydrogen bonding and high viscosity slow down internal swirl and evaporation |

## How to Run the Code
1. Run `Scaling.m` to generate `scaling_factor.mat` (or use the saved file already included).
2. Place your raw backlit image folders (`frame_00001.bmp`, etc.) and laser video files (`.avi` / `.mp4`) in the working folder.
3. Run `dia_calc.m`, `track_internalcirculation_videofiles.m`, and `track_outerflow_videofiles.m` in MATLAB (works with base MATLAB—no extra toolboxes needed).
4. Run `int_cir_plots_table.m` and `plot_outerflow_summary.m` to generate the comparison plots and summary CSV tables.
