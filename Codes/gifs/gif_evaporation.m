%% GENERATE EVAPORATION GIFS FOR ALL 4 FLUIDS
% Script: generate_evaporation_gifs.m
clear; clc; close all;

% Set and create target directories
results_dir = 'Results_Evaporation';
assets_dir  = 'assets';

if ~exist(results_dir, 'dir'), mkdir(results_dir); end
if ~exist(assets_dir, 'dir'),  mkdir(assets_dir);  end

% Target your actual folder from the screenshot
video_base_dir = fullfile(getenv('USERPROFILE'), 'OneDrive', 'Desktop', 'Droplet eavporation');
if ~exist(video_base_dir, 'dir')
    % Fallback if OneDrive is not syncing Desktop
    video_base_dir = fullfile(getenv('USERPROFILE'), 'Desktop', 'Droplet eavporation');
end

fluids = {'water', 'methanol', 'octane', 'isooctane'};
num_gif_frames = 30;         % 30 frames across full evaporation
delay_time     = 0.10;       % Playback speed (10 fps)
grayscale_cmap = repmat(linspace(0, 1, 256)', 1, 3);

for f = 1:length(fluids)
    fluid = fluids{f};

    % Search for videos matching standard naming like "Methanol 2.avi", "Octane 1.avi"
    video_files = dir(fullfile(video_base_dir, sprintf('*%s*.avi', fluid)));

    % Filter out 'internal' or 'outer' videos to get purely evaporation
    pure_evap_file = '';
    for k = 1:length(video_files)
        fname_lower = lower(video_files(k).name);
        if ~contains(fname_lower, 'internal') && ~contains(fname_lower, 'outer') && ~contains(fname_lower, 'stopped')
            pure_evap_file = fullfile(video_files(k).folder, video_files(k).name);
            break;
        end
    end

    if isempty(pure_evap_file)
        fprintf('[SKIPPED] No pure evaporation video found for %s in %s\n', upper(fluid), video_base_dir);
        continue;
    end

    fprintf('Reading %s evaporation from: %s\n', upper(fluid), pure_evap_file);

    % Load video using built-in VideoReader
    v = VideoReader(pure_evap_file);
    total_frames = v.NumFrames;
    sample_indices = round(linspace(1, total_frames, num_gif_frames));

    gif_results_path = fullfile(results_dir, sprintf('%s_evaporation.gif', fluid));
    gif_assets_path  = fullfile(assets_dir,  sprintf('%s_evaporation.gif', fluid));

    for k = 1:length(sample_indices)
        frame_num = sample_indices(k);
        frame = read(v, frame_num);

        % Native Grayscale conversion (No rgb2gray needed)
        if size(frame, 3) == 3
            gray_frame = uint8(0.2989 * double(frame(:,:,1)) + ...
                0.5870 * double(frame(:,:,2)) + ...
                0.1140 * double(frame(:,:,3)));
        else
            gray_frame = frame;
        end

        % Native contrast normalization (No imadjust needed)
        f_double = double(gray_frame);
        low_val  = min(f_double(:));
        high_val = max(f_double(:));
        if high_val > low_val
            norm_frame = uint8(255 * (f_double - low_val) / (high_val - low_val));
        else
            norm_frame = gray_frame;
        end

        % Write to Results_Evaporation
        if k == 1
            imwrite(norm_frame, grayscale_cmap, gif_results_path, 'gif', ...
                'LoopCount', Inf, 'DelayTime', delay_time);
            imwrite(norm_frame, grayscale_cmap, gif_assets_path, 'gif', ...
                'LoopCount', Inf, 'DelayTime', delay_time);
        else
            imwrite(norm_frame, grayscale_cmap, gif_results_path, 'gif', ...
                'WriteMode', 'append', 'DelayTime', delay_time);
            imwrite(norm_frame, grayscale_cmap, gif_assets_path, 'gif', ...
                'WriteMode', 'append', 'DelayTime', delay_time);
        end
    end

    fprintf('--> Successfully saved to:\n    %s\n    %s\n', gif_results_path, gif_assets_path);
end

disp('Evaporation GIFs generated successfully in both Results_Evaporation and assets!');