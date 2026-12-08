import { useEffect, useState } from 'react'
import { Alert, Badge, Box, Button, Group, Paper, PasswordInput, SimpleGrid, Stack, Skeleton, TextInput, Title } from '@mantine/core'
import { IconAlertCircleFilled, IconCalendar, IconCircleCheckFilled, IconKey, IconMail, IconUserEdit } from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { getCurrentUser } from '../utils/currentUser.js'
import { formatDate } from '../utils/time.js'
import { PageHeader, PageShell, SectionCard } from '../components/AppPage.jsx'
import { glassSurface } from '../theme.js'
import UserAvatar from '../components/UserAvatar.jsx'
import { gradientBackground, userGradient } from '../utils/avatar.js'

function Profile() {
    const [user, setUser] = useState(null)

    const [firstName, setFirstName] = useState('')
    const [lastName, setLastName] = useState('')
    const [nameError, setNameError] = useState(null)
    const [nameSuccess, setNameSuccess] = useState(false)
    const [isSavingName, setIsSavingName] = useState(false)

    const [currentPassword, setCurrentPassword] = useState('')
    const [newPassword, setNewPassword] = useState('')
    const [newPasswordConfirmation, setNewPasswordConfirmation] = useState('')
    const [passwordError, setPasswordError] = useState(null)
    const [passwordSuccess, setPasswordSuccess] = useState(false)
    const [isSavingPassword, setIsSavingPassword] = useState(false)

    useEffect(() => {
        const { id } = getCurrentUser()
        apiFetch(`/api/v1/users/${id}`)
            .then(response => response.json())
            .then(data => setUser(data.user))
    }, [])

    useEffect(() => {
        if (user) {
            setFirstName(user.first_name)
            setLastName(user.last_name)
        }
    }, [user])

    const handleNameSubmit = async (e) => {
        e.preventDefault()
        setNameError(null)
        setNameSuccess(false)
        setIsSavingName(true)

        try {
            const response = await apiFetch(`/api/v1/users/${user.id}`, {
                method: 'PATCH',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ user: { first_name: firstName, last_name: lastName } }),
            })
            const data = await response.json()

            if (response.ok) {
                setUser(data.user)
                // keep the saved copy (used by the navbar avatar) in sync with the new name
                localStorage.setItem('user', JSON.stringify({ id: data.user.id, first_name: data.user.first_name, last_name: data.user.last_name }))
                setNameSuccess(true)
            } else {
                setNameError(data.errors?.join(', ') || 'Could not update your name.')
            }
        } catch {
            setNameError('Could not reach the server.')
        } finally {
            setIsSavingName(false)
        }
    }

    const handlePasswordSubmit = async (e) => {
        e.preventDefault()
        setPasswordError(null)
        setPasswordSuccess(false)
        setIsSavingPassword(true)

        try {
            const response = await apiFetch(`/api/v1/users/${user.id}`, {
                method: 'PATCH',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    user: {
                        current_password: currentPassword,
                        password: newPassword,
                        password_confirmation: newPasswordConfirmation,
                    },
                }),
            })
            const data = await response.json()

            if (response.ok) {
                setPasswordSuccess(true)
                setCurrentPassword('')
                setNewPassword('')
                setNewPasswordConfirmation('')
            } else {
                setPasswordError(data.errors?.join(', ') || 'Could not update your password.')
            }
        } catch {
            setPasswordError('Could not reach the server.')
        } finally {
            setIsSavingPassword(false)
        }
    }

    const gradient = userGradient(user?.id ?? getCurrentUser()?.id, 120)

    return (
        <PageShell size="md">
            <PageHeader eyebrow="Account" title="Your" highlight="profile" description="How other people see you on Chattero." />

            <Stack gap="lg">
                {/* Identity card: same banner + avatar look as the cards on the People page */}
                <Paper withBorder radius="lg" style={{ ...glassSurface, overflow: 'hidden' }}>
                    <Box
                        h={110}
                        style={{
                            position: 'relative',
                            overflow: 'hidden',
                            background: gradientBackground(gradient),
                        }}
                    >
                        <Box style={{ position: 'absolute', top: -30, right: 60, width: 110, height: 110, borderRadius: '50%', background: 'rgba(255,255,255,0.14)' }} />
                        <Box style={{ position: 'absolute', bottom: -40, right: -20, width: 140, height: 140, borderRadius: '50%', background: 'rgba(255,255,255,0.1)' }} />
                    </Box>
                    <Group px={{ base: 'lg', sm: 'xl' }} pb="lg" align="flex-start" gap="lg">
                        {/* only the avatar overlaps the banner, the name sits below it */}
                        <UserAvatar user={user ?? getCurrentUser()} size={96} ring style={{ marginTop: -44 }} />
                        {user ? (
                            <Stack gap={6} pt="md" style={{ minWidth: 0 }}>
                                <Title order={2} fw={700} fz={{ base: 22, sm: 26 }}>
                                    {user.first_name} {user.last_name}
                                </Title>
                                <Group gap="xs">
                                    <Badge variant="light" color="teal" radius="xl" leftSection={<IconMail size={12} />} tt="none">
                                        {user.email}
                                    </Badge>
                                    <Badge variant="light" color="blue" radius="xl" leftSection={<IconCalendar size={12} />} tt="none">
                                        Member since {formatDate(user.created_at)}
                                    </Badge>
                                </Group>
                            </Stack>
                        ) : (
                            <Stack gap={8} pt="md">
                                <Skeleton height={22} width={200} />
                                <Skeleton height={16} width={260} />
                            </Stack>
                        )}
                    </Group>
                </Paper>

                <SimpleGrid cols={{ base: 1, md: 2 }} spacing="lg">
                    <SectionCard icon={IconUserEdit} title="Edit name" description="Shown in chats and on the People page.">
                        <Stack gap="md">
                            {nameError && (
                                <Alert variant="light" color="red" icon={<IconAlertCircleFilled size={18} />} withCloseButton onClose={() => setNameError(null)}>
                                    {nameError}
                                </Alert>
                            )}
                            {nameSuccess && (
                                <Alert variant="light" color="teal" icon={<IconCircleCheckFilled size={18} />} withCloseButton onClose={() => setNameSuccess(false)}>
                                    Your name has been updated.
                                </Alert>
                            )}

                            <form onSubmit={handleNameSubmit}>
                                <Stack gap="md">
                                    <TextInput label="First name" radius="md" value={firstName} onChange={(e) => setFirstName(e.target.value)} disabled={!user} />
                                    <TextInput label="Last name" radius="md" value={lastName} onChange={(e) => setLastName(e.target.value)} disabled={!user} />
                                    <Button
                                        type="submit"
                                        fullWidth
                                        radius="xl"
                                        variant="gradient"
                                        gradient={{ from: 'teal', to: 'blue', deg: 60 }}
                                        disabled={!user || isSavingName}
                                        loading={isSavingName}
                                    >
                                        Save name
                                    </Button>
                                </Stack>
                            </form>
                        </Stack>
                    </SectionCard>

                    <SectionCard icon={IconKey} title="Change password" description="You'll need your current password.">
                        <Stack gap="md">
                            {passwordError && (
                                <Alert variant="light" color="red" icon={<IconAlertCircleFilled size={18} />} withCloseButton onClose={() => setPasswordError(null)}>
                                    {passwordError}
                                </Alert>
                            )}
                            {passwordSuccess && (
                                <Alert variant="light" color="teal" icon={<IconCircleCheckFilled size={18} />} withCloseButton onClose={() => setPasswordSuccess(false)}>
                                    Your password has been updated.
                                </Alert>
                            )}

                            <form onSubmit={handlePasswordSubmit}>
                                <Stack gap="md">
                                    <PasswordInput
                                        label="Current password"
                                        radius="md"
                                        value={currentPassword}
                                        onChange={(e) => setCurrentPassword(e.target.value)}
                                        disabled={!user}
                                    />
                                    <PasswordInput
                                        label="New password"
                                        radius="md"
                                        value={newPassword}
                                        onChange={(e) => setNewPassword(e.target.value)}
                                        disabled={!user}
                                    />
                                    <PasswordInput
                                        label="Confirm new password"
                                        radius="md"
                                        value={newPasswordConfirmation}
                                        onChange={(e) => setNewPasswordConfirmation(e.target.value)}
                                        disabled={!user}
                                    />
                                    <Button
                                        type="submit"
                                        fullWidth
                                        radius="xl"
                                        variant="gradient"
                                        gradient={{ from: 'teal', to: 'blue', deg: 60 }}
                                        disabled={!user || isSavingPassword}
                                        loading={isSavingPassword}
                                    >
                                        Update password
                                    </Button>
                                </Stack>
                            </form>
                        </Stack>
                    </SectionCard>
                </SimpleGrid>
            </Stack>
        </PageShell>
    )
}

export default Profile
