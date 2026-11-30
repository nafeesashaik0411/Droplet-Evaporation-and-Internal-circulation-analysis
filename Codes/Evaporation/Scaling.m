%% SCALING SCRIPT: Needle Width Calibration
% =========================================================================
% HOW THIS VALUE WAS OBTAINED:
% 1. Loaded Frame 1 of the droplet video ('Results_water/frame_00001.bmp').
% 2. Zoomed into the dark needle tip at the top of the frame.
% 3. Used [x, y] = ginput(2) to click the left edge, then the right edge.
% 4. Calculated needle_pix = round(abs(x(2) - x(1))), which gave 128 pixels.
% 5. Real needle outer diameter is 2.7 mm (0.27 cm).
% 6. Scaling factor = (0.27 cm) / (128 pixels) = 0.002109375 cm/pixel.
% =========================================================================

calib_file = 'scaling_factor.mat';
needle_dia_real = 0.27; % Outer diameter in cm (2.7 mm)

% Check if calibration is already saved
if exist(calib_file, 'file')
    load(calib_file, 'needle_pix', 'scaling_factor');
    fprintf('Loaded existing calibration: needle_pix = %d px | scaling_factor = %.7f cm/pixel\n', ...
        needle_pix, scaling_factor);
else
    % Measurement routine performed in Command Window
    fprintf('Running needle calibration on frame_00001.bmp...\n');
    I1 = imread(fullfile('Results_water', 'frame_00001.bmp'));

    hFig = figure('Name', 'Measure Needle', 'NumberTitle', 'off');
    imshow(I1);
    title('ZOOM IN FIRST. When ready, press ENTER in Command Window.');

    % Step A: Zoom into needle
    zoom on;
    disp('Step A: Zoom in on needle tip in figure window, then press ENTER in Command Window.');
    pause; 

    % Step B: Two clicks to measure width
    zoom off;
    title('Now click LEFT needle edge, then click RIGHT needle edge.');
    disp('Step B: Click the LEFT edge, then the RIGHT edge of the needle.');
    [x, y] = ginput(2);
    close(hFig);

    needle_pix = round(abs(x(2) - x(1)));

    % Safety fallback if clicks are empty or invalid
    if isempty(needle_pix) || needle_pix < 20
        warning('Measurement was invalid. Using confirmed default of 128 pixels.');
        needle_pix = 128;
    end

    % Physical scaling conversion
    scaling_factor = needle_dia_real / needle_pix; % cm per pixel

    % Save permanently to disk
    save(calib_file, 'needle_pix', 'scaling_factor');
    fprintf('Calibrated & saved: needle_pix = %d px | scaling_factor = %.7f cm/pixel\n', ...
        needle_pix, scaling_factor);
end