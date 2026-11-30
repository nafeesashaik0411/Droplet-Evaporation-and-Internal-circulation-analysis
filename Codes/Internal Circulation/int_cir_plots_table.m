%% GENERATE 4 INTERNAL CIRCULATION TIME PLOTS & CONSOLIDATED SUMMARY TABLE
% Script: plot_internal_circulation_summary.m
clear; clc; close all;

base_dir = 'Results_Internal_Circulation';
out_fig_dir = fullfile(base_dir, 'Summary_Plots');
if ~exist(out_fig_dir, 'dir'), mkdir(out_fig_dir); end

fluids        = { 'Water','methanol', 'octane'};
display_names = {'water','Methanol', 'Octane'};

summary_data = cell(length(fluids), 4);
hFig = figure('Name', 'Internal Circulation Velocity vs Time', 'Color', 'w', 'Position', [100, 100, 1050, 750]);

for f = 1:length(fluids)
    fluid = fluids{f};
    subplot(2, 2, f);
    hold on; box on; grid on;

    all_time = [];
    all_vel  = [];

    csv_files = dir(fullfile(base_dir, fluid, '*.csv'));
    colors = lines(max(length(csv_files), 1));

    for tr = 1:length(csv_files)
        T = readtable(fullfile(csv_files(tr).folder, csv_files(tr).name));
        if ~isempty(T) && ismember('Time_s', T.Properties.VariableNames)
            scatter(T.Time_s, T.Mean_Velocity_mm_per_s, 28, 'MarkerFaceColor', colors(tr,:), ...
                'MarkerEdgeColor', 'none', 'DisplayName', sprintf('Trial %d', tr));
            all_time = [all_time; T.Time_s];
            all_vel  = [all_vel; T.Mean_Velocity_mm_per_s];
        end
    end

    if ~isempty(all_vel)
        % Linear fit trendline across all experimental readings
        [sorted_t, sort_idx] = sort(all_time);
        sorted_v = all_vel(sort_idx);
        p = polyfit(sorted_t, sorted_v, 1);
        t_fit = linspace(min(sorted_t), max(sorted_t), 50);
        plot(t_fit, polyval(p, t_fit), 'r--', 'LineWidth', 1.8, 'DisplayName', 'Mean Trend');

        mean_v = mean(all_vel);
        std_v  = std(all_vel);
        N_pts  = length(all_vel);

        summary_data{f, 1} = display_names{f};
        summary_data{f, 2} = round(mean_v, 3);
        summary_data{f, 3} = round(std_v, 3);
        summary_data{f, 4} = N_pts;
    else
        title(sprintf('%s (No Data Found)', display_names{f}));
        summary_data{f, 1} = display_names{f};
        summary_data{f, 2} = NaN;
        summary_data{f, 3} = NaN;
        summary_data{f, 4} = 0;
        continue;
    end

    xlabel('Time, t (s)', 'FontSize', 10, 'FontWeight', 'bold');
    ylabel('Velocity, V_{ic} (mm/s)', 'FontSize', 10, 'FontWeight', 'bold');
    title(sprintf('%s (Mean: %.2f \\pm %.2f mm/s)', display_names{f}, mean_v, std_v), ...
        'FontSize', 11, 'FontWeight', 'bold');
    legend('Location', 'northeast', 'FontSize', 8);
end

% Save high-resolution 4-plot comparison figure
plot_save_path = fullfile(out_fig_dir, 'Internal_Circulation_4Plots_vs_Time.png');
saveas(hFig, plot_save_path);
fprintf('Saved 4-plot figure to: %s\n', plot_save_path);

% Create and Display Consolidated Summary Table
SummaryTable = cell2table(summary_data, 'VariableNames', ...
    {'Fluid', 'Mean_Velocity_mm_s', 'Std_Dev_mm_s', 'Total_Readings'});

fprintf('\n========================================================================\n');
fprintf('       CONSOLIDATED INTERNAL CIRCULATION AVERAGE VELOCITY TABLE         \n');
fprintf('========================================================================\n');
disp(SummaryTable);

% Save table as CSV for documentation and Rayleigh/Marangoni inputs
table_save_path = fullfile(base_dir, 'Internal_Circulation_Summary_Table.csv');
writetable(SummaryTable, table_save_path);
fprintf('Saved summary table to: %s\n', table_save_path);