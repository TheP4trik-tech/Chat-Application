import { useEffect, useRef, useState } from 'react'
import { Alert, Badge, Box, Button, FileButton, Group, Paper, PasswordInput, SimpleGrid, Stack, Skeleton, TextInput, Title } from '@mantine/core'
import { IconAlertCircleFilled, IconCalendar, IconCamera, IconCircleCheckFilled, IconKey, IconMail, IconTrash, IconUserEdit } from '@tabler/icons-react'
import { apiFetch } from '../api.js'
import { clearSession, getCurrentUser, saveCurrentUser } from '../utils/currentUser.js'
import { formatDate } from '../utils/time.js'
import { PageHeader, PageShell, SectionCard } from '../components/AppPage.jsx'
import { glassSurface } from '../theme.js'
import UserAvatar from '../components/UserAvatar.jsx'
import { gradientBackground, userGradient } from '../utils/avatar.js'

// Must match User::AVATAR_CONTENT_TYPES / AVATAR_MAX_SIZE (app/models/user.rb).
// Checked here only to give a quick message; the server checks again (and sniffs the bytes).
const AVATAR_TYPES = ['image/png', 'image/jpeg', 'image/webp', 'image/gif']
const AVATAR_MAX_BYTES = 2 * 1024 * 1024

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
    const [isSavingPassword, setIsSavingPassword] = useState(false)

    const [avatarError, setAvatarError] = useState(null)
    const [isSavingAvatar, setIsSavingAvatar] = useState(false)
    const resetAvatarInput = useRef(null)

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
                saveCurrentUser(data.user)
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

    // PUT uploads (multipart form, field "avatar"), DELETE goes back to initials.
    // No Content-Type header for the upload: the browser sets multipart + boundary itself.
    const changeAvatar = async (file) => {
        // we already hold the File; clearing the input lets the same image be picked again
        resetAvatarInput.current?.()
        setAvatarError(null)
        if (file) {
            if (!AVATAR_TYPES.includes(file.type)) return setAvatarError('Please choose a PNG, JPEG, WebP or GIF image.')
            if (file.size > AVATAR_MAX_BYTES) return setAvatarError('That image is bigger than 2 MB.')
        }

        setIsSavingAvatar(true)
        try {
            let options = { method: 'DELETE' }
            if (file) {
                const form = new FormData()
                form.append('avatar', file)
                options = { method: 'PUT', body: form }
            }
            const response = await apiFetch(`/api/v1/users/${user.id}/avatar`, options)
            const data = await response.json()

            if (response.ok) {
                setUser(prev => ({ ...prev, avatar_url: data.user.avatar_url }))
                saveCurrentUser(data.user)
            } else {
                setAvatarError(data.errors?.join(', ') || 'Could not update your photo.')
            }
        } catch {
            setAvatarError('Could not reach the server.')
        } finally {
            setIsSavingAvatar(false)
        }
    }

    const handlePasswordSubmit = async (e) => {
        e.preventDefault()
        setPasswordError(null)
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
                // The server revoked every token of this user (all devices), so this
                // session is over too: log out and ask for the new password
                clearSession()
                window.location.href = '/auth?reason=password_changed'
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
                                <Group gap="xs" mt={6}>
                                    {/* resetRef clears the picked file, so choosing the same image again still triggers onChange */}
                                    <FileButton onChange={changeAvatar} accept={AVATAR_TYPES.join(',')} resetRef={resetAvatarInput}>
                                        {(props) => (
                                            <Button {...props} size="xs" radius="xl" variant="light" leftSection={<IconCamera size={14} />} loading={isSavingAvatar}>
                                                {user.avatar_url ? 'Change photo' : 'Upload photo'}
                                            </Button>
                                        )}
                                    </FileButton>
                                    {user.avatar_url && (
                                        <Button size="xs" radius="xl" variant="subtle" color="red" leftSection={<IconTrash size={14} />}
                                                onClick={() => changeAvatar(null)} disabled={isSavingAvatar}>
                                            Remove photo
                                        </Button>
                                    )}
                                </Group>
                                {avatarError && (
                                    <Alert variant="light" color="red" icon={<IconAlertCircleFilled size={18} />} withCloseButton onClose={() => setAvatarError(null)} p="xs">
                                        {avatarError}
                                    </Alert>
                                )}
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
