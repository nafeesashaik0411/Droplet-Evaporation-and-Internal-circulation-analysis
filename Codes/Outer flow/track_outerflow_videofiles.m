%% DEDICATED OUTER FLOW TRACKER (100% TOOLBOX-FREE & MEMORY-SAFE)
% Script: track_outer_flow_videos.m
clear; clc; close all;

% 1. Physical Calibration & Setup
if exist('scaling_factor.mat', 'file')
    load('scaling_factor.mat', 'scaling_factor'); % cm/pixel (0.0021094)
else
    error('scaling_factor.mat not found. Please ensure calibration is saved.');
end

exposure_time = 40015 * 1e-06; % 0.040015 s (from professor's code)
P_pix         = 15;            % Minimum streak size in pixels
step_stride   = 10;            % Process every 10th frame for quick runtime

fluids = {'water', 'methanol', 'octane'};
base_out_dir = 'Results_Outer_Flow';
if ~exist(base_out_dir, 'dir'), mkdir(base_out_dir); end

% Laplacian of Gaussian kernel
log_kernel = [ 0  0  1  0  0;
               0  1  2  1  0;
               1  2 -16 2  1;
               0  1  2  1  0;
               0  0  1  0  0 ];

for f = 1:length(fluids)
    fluid = fluids{f};
    fluid_out_dir = fullfile(base_out_dir, fluid);
    if ~exist(fluid_out_dir, 'dir'), mkdir(fluid_out_dir); end
    
    % Find all AVI/MP4 files for this fluid
    all_vids = [dir(fullfile('**', sprintf('*%s*.avi', fluid))); ...
                dir(fullfile('**', sprintf('*%s*.mp4', fluid)))];
    
    % STRICT FILTER: Include ONLY videos with 'outer' in their filename
    video_candidates = [];
    for v = 1:length(all_vids)
        if contains(lower(all_vids(v).name), 'outer')
            video_candidates = [video_candidates; all_vids(v)];
        end
    end
    
    if isempty(video_candidates)
        fprintf('\n[SKIP] No Outer Flow videos found for "%s".\n', upper(fluid));
        continue;
    end
    
    fprintf('\n=======================================================\n');
    fprintf('ANALYZING OUTER FLOW: %s (%d videos found)\n', upper(fluid), length(video_candidates));
    fprintf('=======================================================\n');
    
    for v_idx = 1:length(video_candidates)
        vid_file = fullfile(video_candidates(v_idx).folder, video_candidates(v_idx).name);
        csv_file = fullfile(fluid_out_dir, sprintf('%s_Outer_Trial_%d.csv', fluid, v_idx));
        
        if exist(csv_file, 'file')
            fprintf('  --> [CACHED] Trial %d already processed: %s\n', v_idx, csv_file);
            continue;
        end
        
        fprintf('  --> Reading Video: %s\n', video_candidates(v_idx).name);
        try
            v = VideoReader(vid_file);
        catch ME
            fprintf('      Warning: Could not open %s: %s\n', vid_file, ME.message);
            continue;
        end
        
        FPS = v.FrameRate;
        if isempty(FPS) || FPS <= 0, FPS = 24; end
        
        % Read first frame to establish ROI mask
        I1 = readFrame(v);
        if size(I1, 3) == 3
            I1 = uint8(0.2989*double(I1(:,:,1)) + 0.5870*double(I1(:,:,2)) + 0.1140*double(I1(:,:,3)));
        end
        [H, W] = size(I1);
        
        % Outer Flow ROI: Annular zone surrounding the droplet boundary
        % Excludes the interior core and needle to measure convective ambient plumes
        X_center = round(W * 0.45); 
        Y_center = round(H * 0.52);
        [Xgrid, Ygrid] = meshgrid(1:W, 1:H);
        dist_sq = ((Xgrid - X_center)/(W*0.35)).^2 + ((Ygrid - Y_center)/(H*0.32)).^2;
        BW_m = (dist_sq >= 0.70) & (dist_sq <= 1.65);
        
        time_list = [];
        vel_list  = [];
        frame_idx = 1;
        
        while hasFrame(v)
            I_raw = readFrame(v);
            frame_idx = frame_idx + 1;
            
            if mod(frame_idx, step_stride) ~= 0, continue; end
            
            if size(I_raw, 3) == 3
                I = uint8(0.2989*double(I_raw(:,:,1)) + 0.5870*double(I_raw(:,:,2)) + 0.1140*double(I_raw(:,:,3)));
            else
                I = I_raw;
            end
            
            % LoG edge filtering restricted to outer boundary
            I_filt = conv2(double(I), log_kernel, 'same');
            BW_edge = (abs(I_filt) > 35) & BW_m;
            
            % Native BFS Connected-Component Extraction
            streaks = get_outer_streak_components(BW_edge, P_pix, H, W);
            
            len_streak = [];
            for s_idx = 1:length(streaks)
                pts = streaks{s_idx};
                r_pts = pts(:, 1);
                c_pts = pts(:, 2);
                
                if (max(r_pts) - min(r_pts) < 3), continue; end
                
                % 2nd-order polynomial fit along plume streamline
                p = polyfit(r_pts, c_pts, 2);
                xx_f = linspace(min(r_pts), max(r_pts), 40);
                yy_f = polyval(p, xx_f);
                
                s = sum(sqrt(diff(xx_f).^2 + diff(yy_f).^2));
                if s > 3.0
                    len_streak(end+1) = s;
                end
            end
            
            if ~isempty(len_streak)
                % Conversion: len_streak (px) * scaling_factor (cm/px) * 10 = mm
                vel_mm_s = (len_streak * scaling_factor * 10) / exposure_time;
                t_sec = frame_idx / FPS;
                
                time_list(end+1) = t_sec;
                vel_list(end+1)  = mean(vel_mm_s);
            end
        end
        
        if ~isempty(vel_list)
            T_out = table(time_list', vel_list', 'VariableNames', {'Time_s', 'Mean_Velocity_mm_per_s'});
            writetable(T_out, csv_file);
            fprintf('  --> Saved: %s (Mean: %.3f mm/s, N = %d)\n', csv_file, mean(vel_list), length(vel_list));
        else
            fprintf('  --> [NOTE] No outer streaks detected for %s Trial %d.\n', fluid, v_idx);
        end
    end
end
disp('Outer flow video extraction complete!');

%% Native Connected Components (BFS Queue - Toolbox Free)
function comp_pixels = get_outer_streak_components(BW, min_size, H, W)
    comp_pixels = {};
    [rows, cols] = find(BW);
    num_pts = length(rows);
    if num_pts < min_size, return; end
    
    visited = false(H, W);
    dr = int32([-1, -1, -1,  0, 0,  1, 1, 1]);
    dc = int32([-1,  0,  1, -1, 1, -1, 0, 1]);
    
    queue_r = zeros(num_pts, 1, 'int32');
    queue_c = zeros(num_pts, 1, 'int32');
    
    for k = 1:num_pts
        r0 = rows(k);
        c0 = cols(k);
        if visited(r0, c0), continue; end
        
        head = 1; tail = 1;
        queue_r(1) = r0; queue_c(1) = c0;
        visited(r0, c0) = true;
        
        while head <= tail
            cr = queue_r(head); cc = queue_c(head);
            head = head + 1;
            for d = 1:8
                nr = cr + dr(d); nc = cc + dc(d);
                if nr >= 1 && nr <= H && nc >= 1 && nc <= W
                    if BW(nr, nc) && ~visited(nr, nc)
                        visited(nr, nc) = true;
                        tail = tail + 1;
                        queue_r(tail) = nr; queue_c(tail) = nc;
                    end
                end
            end
        end
        
        if tail >= min_size
            comp_pixels{end+1} = [double(queue_r(1:tail)), double(queue_c(1:tail))];
        end
    end
end