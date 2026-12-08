import { createTheme } from '@mantine/core'

const theme = createTheme({
  primaryColor: 'teal',
  defaultRadius: 'md',
  fontFamily: 'system-ui, -apple-system, "Segoe UI", Roboto, sans-serif',
})

export const heroGradient =
  'light-dark(linear-gradient(160deg, #e6fbf5 0%, #eef3ff 100%), linear-gradient(160deg, #0d1b17 0%, #0d1324 100%))'

// Frosted-glass card/bar background used across the logged-in app
export const glassSurface = {
    background: 'light-dark(rgba(255, 255, 255, 0.78), rgba(26, 27, 30, 0.72))',
    backdropFilter: 'blur(14px)',
    WebkitBackdropFilter: 'blur(14px)',
    borderColor: 'var(--mantine-color-default-border)',
}

export default theme
