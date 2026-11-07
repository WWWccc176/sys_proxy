return {
  "sphamba/smear-cursor.nvim",
  event = "VeryLazy",
  cond = vim.g.neovide == nil,
  opts = {
    cursor_color = "#00ffcc",
    cursor_color_override = "#00ffcc",
    particles_enabled = true,
    --particle_max_num = 128,
    stiffness = 0.8,
    trailing_stiffness = 0.2,
    trailing_exponent = 8,
    damping = 0.8,
    gradient_exponent = 0,
    hide_cursor_on_load = false,
    --particle_spread = 1.6,
    --particles_per_second = 100,
    --particles_per_length = 100,
    --particle_max_lifetime = 1000,
    --particle_lifetime_distribution_exponent = 10,
    --particle_max_initial_velocity = 128,
    --particle_velocity_from_cursor = 4,
    --particle_random_velocity = 128,
    --particle_damping = 0.15,
    --particle_gravity = 0,
    --min_distance_emit_particles = -1,
  },
  specs = {
    -- disable mini.animate cursor
    {
      "nvim-mini/mini.animate",
      optional = true,
      opts = {
        cursor = { enable = false },
      },
    },
  },
}
