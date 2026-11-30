%% =========================================================================
% DROPLET EVAPORATION DYNAMICS AND KINETICS ANALYSIS (D^2-LAW PIPELINE)
% Script: analyze_evaporation.m
% Author: Shaik Nafeesa
% Description:
%   Automates the extraction of equivalent spherical droplet diameters
%   and evaporation rate constants (K) via optical shadowgraphy.
%   Applies the classical d^2-law: d(t)^2 = d_0^2 - K*t
%
% Features:
%   - Completely toolbox-free (native histogram Otsu segmentation)
%   - Dynamic fluid & trial discovery (supports both structured & legacy paths)
%   - Automatic caching (reads pre-calculated CSVs if images were purged)
%   - Multi-trial regression figure generation per fluid
%   - Master cross-fluid volatility comparison chart & metrics export
% =========================================================================

clearvars -except scaling_factor needle_pix;
close all;
clc;

%% 1. CALIBRATION & EXPERIMENTAL INITIALIZATION
calib_file = 'scaling_factor.mat';
if exist('scaling_factor', 'var')
    % Retain existing variable if present in base workspace
elseif exist(calib_file, 'file')
    load(calib_file, 'scaling_factor');
else
    error('Calibration file "%s" not found. Please run scaling.m first.', calib_file);
end

% Target experimental matrix
fluids     = {'Water', 'Isooctane', 'Octane', 'Methanol'};
FPS        = 24;      % High-speed optical camera frame rate (fps)
step_frame = 100;     % Temporal sampling stride (frames)
max_trials = 5;       % Maximum trials per fluid

% Spatial Region of Interest (ROI) boundaries (pixels)
starting_pixel = 77;   % Upper axial coordinate (below needle tip)
end_pixel      = 440;  % Lower axial coordinate (apex/base boundary)
starting_point = 200;  % Left lateral boundary limit
start          = 199;  % Lateral spatial offset reference
end_point      = 600;  % Right lateral boundary limit

% Standardized output directories
graph_dir = fullfile('Results_Evaporation', 'Graphs');
data_dir  = fullfile('Results_Evaporation', 'Datasets');
if ~exist(graph_dir, 'dir'), mkdir(graph_dir); end
if ~exist(data_dir, 'dir'),  mkdir(data_dir);  end

master_summary = table();

%% 2. PIPELINE EXECUTION ACROSS ALL FLUIDS & TRIALS
for f_idx = 1:length(fluids)
    fluid = fluids{f_idx};
    fluid_title = [upper(fluid(1)), lower(fluid(2:end))];
    
    fprintf('\n=======================================================\n');
    fprintf('ANALYZING DROPLET EVAPORATION DYNAMICS: %s\n', upper(fluid_title));
    fprintf('=======================================================\n');
    
    K_trial_list = [];
    trial_plot_data = {};
    
    for trial = 1:max_trials
        % Standard target CSV paths
        csv_file = fullfile(data_dir, sprintf('%s_Trial_%d_Kinetics.csv', fluid_title, trial));
        
        % Legacy CSV paths for cached retrieval
        legacy_csv_candidates = {
            fullfile(sprintf('Results_%s_%d', lower(fluid), trial), 'Droplet_Evaporation_Kinetics.csv'), ...
            fullfile(sprintf('Results_%s', lower(fluid)), 'Droplet_Evaporation_Kinetics.csv'), ...
            fullfile(sprintf('Results_%s_%d', fluid, trial), 'Droplet_Evaporation_Kinetics.csv'), ...
            fullfile(sprintf('Results_%s', fluid), 'Droplet_Evaporation_Kinetics.csv')
        };
        
        t_v = []; d2_v = []; d_v = []; vol_v = [];
        loaded_from_cache = false;
        
        % Step 2A: Check for pre-existing CSV cache
        if exist(csv_file, 'file')
            T_data = readtable(csv_file);
            t_v   = T_data.Time_s;
            d2_v  = T_data.D2_mm2;
            loaded_from_cache = true;
            fprintf('  [%s | Trial %d] Loaded from existing CSV.\n', fluid_title, trial);
        else
            for lc = 1:length(legacy_csv_candidates)
                if exist(legacy_csv_candidates{lc}, 'file') && trial == 1
                    T_data = readtable(legacy_csv_candidates{lc});
                    t_v   = T_data.Time_s;
                    d2_v  = T_data.D2_mm2;
                    writetable(T_data, csv_file);
                    loaded_from_cache = true;
                    fprintf('  [%s | Trial %d] Cached from legacy CSV: %s\n', fluid_title, trial, legacy_csv_candidates{lc});
                    break;
                end
            end
        end
        
        % Step 2B: Process raw image frames if no CSV cache exists
        if ~loaded_from_cache
            % Search all standard and legacy folder conventions
            candidate_dirs = {
                fullfile('Raw_Frames', 'Evaporation', fluid_title, sprintf('Trial_%d', trial)), ...
                fullfile('Raw_Frames', 'Evaporation', lower(fluid), sprintf('Trial_%d', trial)), ...
                sprintf('Results_%s_%d', lower(fluid), trial), ...
                sprintf('Results_%s_%d', fluid_title, trial), ...
                sprintf('Results_%s', lower(fluid)), ...
                sprintf('Results_%s', fluid_title)
            };
            
            folder = '';
            for d = 1:length(candidate_dirs)
                if exist(candidate_dirs{d}, 'dir')
                    % Verify the directory contains image frames
                    test_frames = dir(fullfile(candidate_dirs{d}, 'frame_*.bmp'));
                    if ~isempty(test_frames)
                        folder = candidate_dirs{d};
                        break;
                    end
                end
            end
            
            if isempty(folder)
                continue; % Trial not recorded or extracted; skip to next
            end
            
            frames = dir(fullfile(folder, 'frame_*.bmp'));
            total_frames = length(frames);
            if total_frames == 0, continue; end
            
            frame_idx = 1:step_frame:total_frames;
            N_pts = length(frame_idx);
            
            Dia  = zeros(N_pts, 1);
            Vol  = zeros(N_pts, 1);
            Time = zeros(N_pts, 1);
            
            for i = 1:N_pts
                k = frame_idx(i);
                fname = fullfile(folder, sprintf('frame_%05d.bmp', k));
                if ~exist(fname, 'file'), continue; end
                
                I = imread(fname);
                if size(I, 3) == 3
                    I = uint8(0.2989*double(I(:,:,1)) + 0.5870*double(I(:,:,2)) + 0.1140*double(I(:,:,3)));
                end
                
                % Native Otsu binarization
                counts = histcounts(double(I(:)), 0:256);
                p = counts / sum(counts);
                omega = cumsum(p);
                mu = cumsum(p .* (1:256));
                sigma_b2 = ((mu(end)*omega - mu).^2) ./ (omega .* (1 - omega) + eps);
                [~, m_idx] = max(sigma_b2);
                IBW = I > (m_idx - 1);
                
                lll = 0; x = []; y = [];
                % Left droplet boundary
                for r = starting_pixel:end_pixel
                    dark = find(IBW(r, starting_point:end_point) == 0);
                    if ~isempty(dark)
                        lll = lll + 1;
                        x(lll) = start + min(dark);
                        y(lll) = r;
                    end
                end
                nn = lll;
                
                % Right droplet boundary
                for r = starting_pixel:end_pixel
                    dark = find(IBW(r, starting_point:end_point) == 0);
                    if ~isempty(dark)
                        lll = lll + 1;
                        x(lll) = start + max(dark);
                        y(lll) = r;
                    end
                end
                
                if nn < 5 || (lll - nn) < 5, continue; end
                
                % Centroidal symmetry & circular slice disk quadrature
                Xo = 0.5 * (max(x) + min(x));
                A1 = pi * (Xo - x(1:nn)).^2;
                A2 = pi * (Xo - x(nn+1:lll)).^2;
                
                dy1 = 1; if length(y) >= 3, dy1 = max(1, abs(y(3) - y(2))); end
                dy2 = 1; if length(y) >= (nn+2), dy2 = max(1, abs(y(nn+2) - y(nn+1))); end
                
                Vol1 = trapz(A1) * dy1;
                Vol2 = trapz(A2) * dy2;
                d_eq = 0.5 * ((6 * Vol1 / pi)^(1/3) + (6 * Vol2 / pi)^(1/3));
                
                Dia(i)  = d_eq * scaling_factor;                 % cm
                Vol(i)  = (pi * (Dia(i)^3) / 6) * 1e3;           % microliters
                Time(i) = (k - 1) / FPS;                         % seconds
            end
            
            valid = Dia > 0;
            t_v   = Time(valid);
            d_v   = Dia(valid) * 10; % mm
            d2_v  = d_v.^2;          % mm^2
            vol_v = Vol(valid);
            
            % Save computed kinetics to CSV
            if length(t_v) > 2
                res_tbl = table(t_v, d_v, d2_v, vol_v, ...
                    'VariableNames', {'Time_s', 'Diameter_mm', 'D2_mm2', 'Volume_uL'});
                writetable(res_tbl, csv_file);
            end
        end
        
        % Step 2C: Linear regression fit (d^2-law)
        if length(t_v) > 2
            p_fit = polyfit(t_v, d2_v, 1);
            K_min = -p_fit(1) * 60; % mm^2/min
            K_trial_list(end+1) = K_min;
            
            tr_idx = length(K_trial_list);
            trial_plot_data{tr_idx}.Time  = t_v;
            trial_plot_data{tr_idx}.D2    = d2_v;
            trial_plot_data{tr_idx}.Fit   = p_fit;
            trial_plot_data{tr_idx}.K     = K_min;
            trial_plot_data{tr_idx}.Trial = trial;
            
            fprintf('  [%s | Trial %d] Evaluated K = %.4f mm^2/min\n', fluid_title, trial, K_min);
        end
    end
    
    %% 3. MULTI-TRIAL COMPOSITE PLOT FOR CURRENT FLUID
    if ~isempty(K_trial_list)
        hFluidFig = figure('Name', sprintf('%s Evaporation Analysis', fluid_title), ...
                           'Color', 'w', 'Position', [150, 150, 800, 520], 'Visible', 'on');
        hold on;
        colors = lines(length(K_trial_list));
        
        for p = 1:length(K_trial_list)
            % Experimental data points
            plot(trial_plot_data{p}.Time, trial_plot_data{p}.D2, 'o', ...
                'Color', colors(p,:), 'MarkerFaceColor', colors(p,:), 'MarkerSize', 3.5, ...
                'DisplayName', sprintf('Trial %d (K = %.4f mm^2/min)', ...
                trial_plot_data{p}.Trial, trial_plot_data{p}.K));
            
            % Linear regression fit
            plot(trial_plot_data{p}.Time, polyval(trial_plot_data{p}.Fit, trial_plot_data{p}.Time), ...
                '-', 'Color', colors(p,:), 'LineWidth', 1.5, 'HandleVisibility', 'off');
        end
        
        mean_K = mean(K_trial_list);
        std_K  = std(K_trial_list);
        
        xlabel('Time, t (s)', 'FontSize', 11, 'FontWeight', 'bold');
        ylabel('D^2 (mm^2)', 'FontSize', 11, 'FontWeight', 'bold');
        title(sprintf('%s Droplets (Mean K = %.4f \\pm %.4f mm^2/min)', ...
            fluid_title, mean_K, std_K), 'FontSize', 12, 'FontWeight', 'bold');
        legend('Location', 'northeast', 'FontSize', 9);
        grid on; box on;
        
        % Save trial composite figure
        fluid_plot_path = fullfile(graph_dir, sprintf('%s_Evaporation_Comparison.png', fluid_title));
        saveas(hFluidFig, fluid_plot_path);
        fprintf('  ==> Multi-trial graph saved: %s\n', fluid_plot_path);
        
        % Append fluid metrics to master summary table
        master_summary = [master_summary; table({fluid_title}, mean_K, std_K, length(K_trial_list), ...
            'VariableNames', {'Fluid', 'Mean_K_mm2_per_min', 'Std_Dev', 'Completed_Trials'})];
    else
        fprintf('  [NOTE] No trial data available for %s. Skipping plot.\n', fluid_title);
    end
end

%% 4. MASTER VOLATILITY COMPARISON & DATASET SUMMARY
if ~isempty(master_summary)
    summary_path = fullfile('Results_Evaporation', 'Overall_Fluid_Kinetics_Summary.csv');
    writetable(master_summary, summary_path);
    
    hBar = figure('Name', 'Comparative Droplet Evaporation Kinetics', ...
                  'Color', 'w', 'Position', [200, 200, 850, 520], 'Visible', 'on');
    b = bar(categorical(master_summary.Fluid), master_summary.Mean_K_mm2_per_min, ...
            0.55, 'FaceColor', [0.2 0.45 0.75], 'EdgeColor', 'none');
    hold on;
    errorbar(categorical(master_summary.Fluid), master_summary.Mean_K_mm2_per_min, ...
             master_summary.Std_Dev, 'k.', 'LineWidth', 1.3, 'CapSize', 12);
         
    ylabel('Evaporation Rate Constant, K (mm^2/min)', 'FontSize', 11, 'FontWeight', 'bold');
    title('Comparative Droplet Evaporation Kinetics (d^2-Law)', 'FontSize', 13, 'FontWeight', 'bold');
    grid on; box on;
    
    bar_plot_path = fullfile(graph_dir, 'Fluid_Volatility_Comparison.png');
    saveas(hBar, bar_plot_path);
    
    fprintf('\n================ COMPREHENSIVE FLUID SUMMARY ================\n');
    disp(master_summary);
    fprintf('Results saved successfully to:\n');
    fprintf('  - Summary Table: %s\n', summary_path);
    fprintf('  - Graphs Folder: %s\n', graph_dir);
    fprintf('=============================================================\n');
end