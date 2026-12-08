import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router'
import { Alert, Box, Button, Center, Group, List, Modal, SegmentedControl, Stack, Text, TextInput, ThemeIcon, useMantineColorScheme } from '@mantine/core'
import {
    IconAlertCircleFilled,
    IconAlertTriangleFilled,
    IconDeviceDesktop,
    IconMoon,
    IconPalette,
    IconSun,
    IconTrash,
} from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { clearSession, getCurrentUser } from '../utils/currentUser.js'
import { PageHeader, PageShell, SectionCard } from '../components/AppPage.jsx'

function ModeLabel({ icon: Icon, label }) {
    return (
        <Center style={{ gap: 8 }}>
            <Icon size={16} />
            <span>{label}</span>
        </Center>
    )
}

function AppearanceCard() {
    const { colorScheme, setColorScheme } = useMantineColorScheme()
    return (
        <SectionCard icon={IconPalette} title="Appearance" description="Light, dark, or follow your device's setting.">
            <SegmentedControl
                fullWidth
                radius="xl"
                size="md"
                color="teal"
                value={colorScheme}
                onChange={setColorScheme}
                data={[
                    { value: 'light', label: <ModeLabel icon={IconSun} label="Light" /> },
                    { value: 'dark', label: <ModeLabel icon={IconMoon} label="Dark" /> },
                    { value: 'auto', label: <ModeLabel icon={IconDeviceDesktop} label="System" /> },
                ]}
            />
        </SectionCard>
    )
}

function DeleteAccountCard() {
    const navigate = useNavigate()
    const [email, setEmail] = useState(null)
    const [opened, setOpened] = useState(false)
    const [typedEmail, setTypedEmail] = useState('')
    const [error, setError] = useState(null)
    const [deleting, setDeleting] = useState(false)

    // The account's real email (only you get it back from /users/:id for yourself)
    useEffect(() => {
        const id = getCurrentUser()?.id
        if (!id) return
        apiFetch(`/api/v1/users/${id}`)
            .then(response => response.json())
            .then(data => setEmail(data.user?.email ?? null))
    }, [])

    // The button only unlocks once the typed email matches. The backend checks it again,
    // because anything in the browser can be bypassed.
    const matches = email !== null && typedEmail.trim().toLowerCase() === email.toLowerCase()

    const closeModal = () => {
        setOpened(false)
        setTypedEmail('')
        setError(null)
    }

    const handleDelete = async (e) => {
        e.preventDefault()
        if (!matches || deleting) return

        setDeleting(true)
        setError(null)
        try {
            const response = await apiFetch(`/api/v1/users/${getCurrentUser().id}`, {
                method: 'DELETE',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ email: typedEmail.trim() }),
            })
            if (response.ok) {
                clearSession()
                navigate('/about', { replace: true })
            } else {
                const data = await response.json().catch(() => ({}))
                setError(data.errors?.join(', ') || 'Could not delete your account.')
            }
        } catch {
            setError('Could not reach the server.')
        } finally {
            setDeleting(false)
        }
    }

    return (
        <>
            <SectionCard
                tone="danger"
                icon={IconTrash}
                title="Delete account"
                description="Permanently removes your account, all your chats and every message in them."
            >
                <Group justify="space-between" gap="md">
                    <Text size="sm" c="dimmed" maw={420}>
                        This can't be undone. The people you talked to will lose those conversations too.
                    </Text>
                    <Button color="red" variant="light" radius="xl" leftSection={<IconTrash size={16} />} onClick={() => setOpened(true)}>
                        Delete my account
                    </Button>
                </Group>
            </SectionCard>

            <Modal opened={opened} onClose={closeModal} centered radius="lg" withCloseButton={false} padding="xl">
                <form onSubmit={handleDelete}>
                    <Stack gap="md">
                        <Group gap="sm" wrap="nowrap">
                            <ThemeIcon size={44} radius="xl" color="red" variant="light">
                                <IconAlertTriangleFilled size={22} />
                            </ThemeIcon>
                            <div>
                                <Text fw={700} size="lg">
                                    Delete your account?
                                </Text>
                                <Text size="sm" c="dimmed">
                                    This is permanent.
                                </Text>
                            </div>
                        </Group>

                        <Box>
                            <Text size="sm" mb={6}>
                                This will delete:
                            </Text>
                            <List size="sm" spacing={4} c="dimmed">
                                <List.Item>your profile and login</List.Item>
                                <List.Item>all your chats, for both people in them</List.Item>
                                <List.Item>every message in those chats</List.Item>
                            </List>
                        </Box>

                        {error && (
                            <Alert variant="light" color="red" icon={<IconAlertCircleFilled size={18} />}>
                                {error}
                            </Alert>
                        )}

                        <TextInput
                            label={
                                <Text span size="sm">
                                    Type <Text span fw={700}>{email ?? 'your email'}</Text> to confirm
                                </Text>
                            }
                            placeholder={email ?? ''}
                            radius="md"
                            value={typedEmail}
                            onChange={(e) => setTypedEmail(e.target.value)}
                            autoComplete="off"
                            data-autofocus
                        />

                        <Group justify="flex-end" gap="sm" mt="xs">
                            <Button variant="default" radius="xl" onClick={closeModal}>
                                Cancel
                            </Button>
                            <Button type="submit" color="red" radius="xl" disabled={!matches} loading={deleting} leftSection={<IconTrash size={16} />}>
                                Delete forever
                            </Button>
                        </Group>
                    </Stack>
                </form>
            </Modal>
        </>
    )
}

function Settings() {
    return (
        <PageShell size="md">
            <PageHeader eyebrow="Account" title="Your" highlight="settings" description="Make Chattero look the way you like, or leave for good." />
            <Stack gap="lg">
                <AppearanceCard />
                <DeleteAccountCard />
            </Stack>
        </PageShell>
    )
}

export default Settings
