%% DEDICATED INTERNAL CIRCULATION TRACKER (100% TOOLBOX-FREE)
% Script: track_internal_circulation_videos.m
clear; clc; close all;

% 1. Physical Calibration & Parameters
if exist('scaling_factor.mat', 'file')
    load('scaling_factor.mat', 'scaling_factor'); % cm/pixel (0.0021094)[cite: 4]
else
    error('scaling_factor.mat not found. Please ensure calibration is saved.');
end

exposure_time = 40015 * 1e-06; % 0.040015 s (from professor's script)[cite: 6, 7]
P_pix         = 15;            % Filter connected speckles < 15 px[cite: 5, 6]
step_stride   = 10;            % Process every 10th frame for fast runtime

fluids = {'water', 'methanol', 'octane'};
base_out_dir = 'Results_Internal_Circulation';
if ~exist(base_out_dir, 'dir'), mkdir(base_out_dir); end

% Laplacian of Gaussian kernel (native edge detection approximation)[cite: 5, 6]
log_kernel = [ 0  0  1  0  0;
               0  1  2  1  0;
               1  2 -16 2  1;
               0  1  2  1  0;
               0  0  1  0  0 ];

for f = 1:length(fluids)
    fluid = fluids{f};
    fluid_out_dir = fullfile(base_out_dir, fluid);
    if ~exist(fluid_out_dir, 'dir'), mkdir(fluid_out_dir); end
    
    % Find all video candidates
    all_vids = [dir(fullfile('**', sprintf('*%s*.avi', fluid))); ...
                dir(fullfile('**', sprintf('*%s*.mp4', fluid)))];
    
    % STRICT FILTER: Exclude any video with 'outer' in its filename
    video_candidates = [];
    for v = 1:length(all_vids)
        name_lower = lower(all_vids(v).name);
        if ~contains(name_lower, 'outer')
            video_candidates = [video_candidates; all_vids(v)];
        end
    end
    
    if isempty(video_candidates)
        fprintf('\n[SKIP] No Internal Circulation videos found for "%s".\n', upper(fluid));
        continue;
    end
    
    fprintf('\n=======================================================\n');
    fprintf('ANALYZING INTERNAL CIRCULATION: %s (%d videos found)\n', upper(fluid), length(video_candidates));
    fprintf('=======================================================\n');
    
    for v_idx = 1:length(video_candidates)
        vid_file = fullfile(video_candidates(v_idx).folder, video_candidates(v_idx).name);
        csv_file = fullfile(fluid_out_dir, sprintf('%s_Internal_Trial_%d.csv', fluid, v_idx));
        
        if exist(csv_file, 'file')
            fprintf('  --> [CACHED] Trial %d already exists: %s\n', v_idx, csv_file);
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
        
        % Read first frame to define internal elliptical ROI[cite: 5, 6, 7]
        I1 = readFrame(v);
        if size(I1, 3) == 3
            I1 = uint8(0.2989*double(I1(:,:,1)) + 0.5870*double(I1(:,:,2)) + 0.1140*double(I1(:,:,3)));
        end
        [H, W] = size(I1);
        
        % Elliptical mask centered inside the droplet interior[cite: 5, 6, 7]
        X_mask  = round(W * 0.45); 
        Y_mask  = round(H * 0.52);
        DX_mask = round(W * 0.28); 
        DY_mask = round(H * 0.25);
        [Xgrid, Ygrid] = meshgrid(1:W, 1:H);
        BW_m = (((Xgrid - X_mask) / DX_mask).^2 + ((Ygrid - Y_mask) / DY_mask).^2) <= 1;
        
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
            
            % Native 2D LoG edge filter[cite: 5, 6]
            I_filt = conv2(double(I), log_kernel, 'same');
            BW_edge = (abs(I_filt) > 35) & BW_m;
            
            % Native BFS Connected-Component Extraction (zero toolbox dependency)
            streaks = get_streak_components(BW_edge, P_pix, H, W);
            
            len_streak = [];
            for s_idx = 1:length(streaks)
                pts = streaks{s_idx};
                r_pts = pts(:, 1);
                c_pts = pts(:, 2);
                
                if (max(r_pts) - min(r_pts) < 3), continue; end
                
                % 2nd-order polynomial arc fit along streamline[cite: 5, 6]
                p = polyfit(r_pts, c_pts, 2);
                xx_f = linspace(min(r_pts), max(r_pts), 40);
                yy_f = polyval(p, xx_f);
                
                % Arc length numerical integration[cite: 5, 6]
                s = sum(sqrt(diff(xx_f).^2 + diff(yy_f).^2));
                if s > 3.0 % Filter out stationary noise
                    len_streak(end+1) = s;
                end
            end
            
            if ~isempty(len_streak)
                % Conversion: len_streak (px) * scaling_factor (cm/px) * 10 = mm
                % vel = mm / exposure_time = mm/s[cite: 4, 5, 6]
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
            fprintf('  --> [NOTE] No streaks detected for %s Trial %d.\n', fluid, v_idx);
        end
    end
end
disp('Internal circulation video extraction complete!');

%% Native Connected Components (BFS Queue - Toolbox Free)
function comp_pixels = get_streak_components(BW, min_size, H, W)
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