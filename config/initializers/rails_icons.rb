RailsIcons.configure do |config|
  config.default_library = "tabler"

  # Only the icons the ERB pages use are in app/assets/svg/icons/tabler, copied from
  # frontend/node_modules/@tabler/icons (same set and version as the React app's
  # @tabler/icons-react). Don't run `rails_icons:sync`: it would add ~10,000 files.
  # A new icon: copy its outline/ or filled/ SVG from there.
  config.libraries.tabler.outline.default.css = "shrink-0"
  config.libraries.tabler.filled.default.css = "shrink-0"
end
