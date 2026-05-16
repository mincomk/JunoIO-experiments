using Plots

# Enable interactive plotting (opens a window)
gr()

# 1. Initialize the main plot for Vertical Speed
p_sim_vs = plot(
    Float64[], Float64[],
    label="Vertical Speed (m/s)",
    xlabel="Time (s)",
    ylabel="Speed",
    xlims=(0, 60),       # Adjust based on expected flight duration
    ylims=(-50, 10),     # Adjust based on expected speeds
    color=:blue,
    legend=:topleft
)

# 2. Create a twin y-axis on the exact same plot for Throttle
p_sim_throttle = plot(
    Float64[], Float64[],
    label="Throttle",
    ylabel="Throttle (0-1)",
    ylims=(-0.05, 1.05), # 0 to 1 with a little padding
    color=:red,
    legend=:topright
)

# Display the initial empty plot window
display(p_sim_vs, p_sim_throttle)
