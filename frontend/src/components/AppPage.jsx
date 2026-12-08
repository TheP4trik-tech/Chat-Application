import { motion, useReducedMotion } from 'framer-motion'
import { Badge, Box, Container, Group, Paper, Stack, Text, ThemeIcon, Title } from '@mantine/core'
import { textGradient } from '../utils/textGradient.js'
import { glassSurface } from '../theme.js'

// Shared building blocks for every logged-in page (Chats, Users, Profile, Settings),
// so moving between them feels like one app. Same visual language as the About page:
// soft teal/blue backdrop, glassy cards, pill badges, teal→blue gradients.


// Static (not animated) version of the About page aurora, fixed behind the app
export function AppBackdrop() {
    return (
        <Box aria-hidden style={{ position: 'fixed', inset: 0, overflow: 'hidden', pointerEvents: 'none', zIndex: 0 }}>
            <Box
                style={{
                    position: 'absolute',
                    top: '-18%',
                    left: '-12%',
                    width: 560,
                    height: 560,
                    borderRadius: '50%',
                    background: 'radial-gradient(circle, rgba(18,184,134,0.28), transparent 70%)',
                    filter: 'blur(50px)',
                }}
            />
            <Box
                style={{
                    position: 'absolute',
                    bottom: '-20%',
                    right: '-12%',
                    width: 620,
                    height: 620,
                    borderRadius: '50%',
                    background: 'radial-gradient(circle, rgba(76,110,245,0.24), transparent 70%)',
                    filter: 'blur(60px)',
                }}
            />
        </Box>
    )
}

export function PageShell({ size = 'lg', children }) {
    const prefersReducedMotion = useReducedMotion()
    return (
        <Container
            size={size}
            pt={{ base: 24, sm: 40 }}
            style={{ position: 'relative', paddingBottom: 'calc(var(--app-bottom-h) + 48px)' }}
        >
            <motion.div
                initial={prefersReducedMotion ? { opacity: 0 } : { opacity: 0, y: 12 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.3, ease: 'easeOut' }}
            >
                {children}
            </motion.div>
        </Container>
    )
}

// eyebrow = small pill above the title (like "Why Chattero" on About)
// highlight = part of the title painted with the brand gradient
export function PageHeader({ eyebrow, title, highlight, description, right }) {
    return (
        <Group justify="space-between" align="flex-end" mb="xl" gap="md">
            <Stack gap={8}>
                {eyebrow && (
                    <Badge variant="light" color="teal" radius="xl" size="md" w="fit-content">
                        {eyebrow}
                    </Badge>
                )}
                <Title order={1} fw={700} fz={{ base: 28, sm: 36 }} lh={1.1}>
                    {title}
                    {highlight && (
                        <>
                            {' '}
                            <Text span inherit style={textGradient('teal', 'blue', 45)}>
                                {highlight}
                            </Text>
                        </>
                    )}
                </Title>
                {description && (
                    <Text c="dimmed" maw={520}>
                        {description}
                    </Text>
                )}
            </Stack>
            {right}
        </Group>
    )
}

// tone="danger" turns the card red (used for deleting the account)
export function SectionCard({ icon: Icon, title, description, tone = 'default', children, ...props }) {
    const danger = tone === 'danger'
    return (
        <Paper
            withBorder
            radius="lg"
            p={{ base: 'lg', sm: 'xl' }}
            {...props}
            style={{
                ...glassSurface,
                ...(danger ? { borderColor: 'light-dark(var(--mantine-color-red-3), var(--mantine-color-red-9))' } : {}),
                ...props.style,
            }}
        >
            {(title || Icon) && (
                <Group gap="sm" mb="lg" wrap="nowrap" align="flex-start">
                    {Icon && (
                        <ThemeIcon
                            size={40}
                            radius="md"
                            variant={danger ? 'light' : 'gradient'}
                            color={danger ? 'red' : undefined}
                            gradient={danger ? undefined : { from: 'teal', to: 'blue', deg: 45 }}
                        >
                            <Icon size={20} />
                        </ThemeIcon>
                    )}
                    <div>
                        <Text fw={600} c={danger ? 'red' : undefined}>
                            {title}
                        </Text>
                        {description && (
                            <Text size="sm" c="dimmed">
                                {description}
                            </Text>
                        )}
                    </div>
                </Group>
            )}
            {children}
        </Paper>
    )
}
