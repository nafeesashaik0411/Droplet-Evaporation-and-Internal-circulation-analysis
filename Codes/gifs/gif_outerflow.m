%% GENERATE OUTER FLOW SHOWCASE GIFS DIRECTLY FROM VIDEOS (100% TOOLBOX-FREE)
% Script: gif_outerflow.m
clear; clc; close all;

assets_dir = 'assets';
if ~exist(assets_dir, 'dir')
    mkdir(assets_dir);
end

fluids = {'water', 'methanol', 'octane', 'isooctane'};
num_gif_frames = 25; % Number of frames in the looping animation

for f = 1:length(fluids)
    fluid = fluids{f};

    % Search for AVI/MP4 video files matching this fluid
    all_vids = [dir(fullfile('**', sprintf('*%s*.avi', fluid))); ...
        dir(fullfile('**', sprintf('*%s*.mp4', fluid)))];

    % STRICT FILTER: Include ONLY videos with 'outer' in their filename
    vid_candidates = [];
    for v = 1:length(all_vids)
        if contains(lower(all_vids(v).name), 'outer')
            vid_candidates = [vid_candidates; all_vids(v)];
        end
    end

    if isempty(vid_candidates)
        fprintf('[SKIP] No Outer Flow video found for %s.\n', upper(fluid));
        continue;
    end

    % Use Trial 1 video
    vid_path = fullfile(vid_candidates(1).folder, vid_candidates(1).name);
    fprintf('Reading Outer Flow video for %s: %s ...\n', upper(fluid), vid_candidates(1).name);

    v_obj = VideoReader(vid_path);
    total_f = floor(v_obj.Duration * v_obj.FrameRate);
    if total_f <= 0, total_f = 200; end

    % Sample 25 evenly spaced frames from the first 200 frames
    sample_indices = round(linspace(1, min(total_f, 200), num_gif_frames));

    gif_path = fullfile(assets_dir, sprintf('%s_outer_flow.gif', fluid));

    for k = 1:length(sample_indices)
        frame_idx = sample_indices(k);

        % Read specific frame directly from video
        if frame_idx <= v_obj.NumFrames
            img = read(v_obj, frame_idx);
        else
            break;
        end

        % Native grayscale conversion
        if size(img, 3) == 3
            img = uint8(0.2989 * double(img(:,:,1)) + 0.5870 * double(img(:,:,2)) + 0.1140 * double(img(:,:,3)));
        end

        % Native contrast enhancement so faint ambient vapor plumes stand out clearly
        img_d = double(img);
        low_val = min(img_d(:));
        high_val = max(img_d(:));
        if high_val > low_val
            img = uint8(255 * (img_d - low_val) / (high_val - low_val));
        end

        % Write GIF using standard grayscale colormap
        cmap = repmat(linspace(0, 1, 256)', 1, 3);

        if k == 1
            imwrite(img, cmap, gif_path, 'gif', 'LoopCount', Inf, 'DelayTime', 0.08);
        else
            imwrite(img, cmap, gif_path, 'gif', 'WriteMode', 'append', 'DelayTime', 0.08);
        end
    end

    fprintf('--> Successfully created: %s\n', gif_path);
end

disp('All Outer Flow GIFs created directly from video files!');