import { useEffect, useState } from 'react'
import { Alert, Avatar, Box, Button, Container, Paper, PasswordInput, SimpleGrid, Stack, Skeleton, Text, TextInput, Title } from '@mantine/core'
import { IconAlertCircleFilled, IconCircleCheckFilled } from '@tabler/icons-react'
import { apiFetch } from '../api.js'

function gradientBar() {
    return (
        <Box
            style={{
                height: 4,
                margin: '-1.5rem -1.5rem 1.5rem',
                background: 'linear-gradient(90deg, var(--mantine-color-teal-6), var(--mantine-color-blue-6))',
            }}
        />
    )
}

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
        const { id } = JSON.parse(localStorage.getItem('user'))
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

    return (
        <Container size="md" py={60}>
            <Stack align="center" gap="xl">
                <Title order={2}>Profile</Title>

                <Paper withBorder radius="lg" p="xl" w={420} style={{ overflow: 'hidden' }}>
                    {gradientBar()}
                    <Stack align="center" gap="xs">
                        <Avatar size={72} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 45 }}>
                            {user ? `${user.first_name?.[0] ?? ''}${user.last_name?.[0] ?? ''}` : ''}
                        </Avatar>
                        {user ? (
                            <>
                                <Title order={3} fw={600}>
                                    {user.first_name} {user.last_name}
                                </Title>
                                <Text c="dimmed" size="sm">
                                    {user.email}
                                </Text>
                            </>
                        ) : (
                            <Stack align="center" gap={6} w="100%" mt="xs">
                                <Skeleton height={20} width="60%" />
                                <Skeleton height={14} width="40%" />
                            </Stack>
                        )}
                    </Stack>
                </Paper>

                <SimpleGrid cols={{ base: 1, md: 2 }} spacing="lg" w="100%">
                    <Paper withBorder radius="lg" p="xl" style={{ overflow: 'hidden' }}>
                        {gradientBar()}
                        <Stack gap="md">
                            <Text fw={600}>Edit name</Text>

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
                                    <TextInput label="First name" value={firstName} onChange={(e) => setFirstName(e.target.value)} disabled={!user} />
                                    <TextInput label="Last name" value={lastName} onChange={(e) => setLastName(e.target.value)} disabled={!user} />
                                    <Button
                                        type="submit"
                                        fullWidth
                                        radius="md"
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
                    </Paper>

                    <Paper withBorder radius="lg" p="xl" style={{ overflow: 'hidden' }}>
                        {gradientBar()}
                        <Stack gap="md">
                            <Text fw={600}>Change password</Text>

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
                                        value={currentPassword}
                                        onChange={(e) => setCurrentPassword(e.target.value)}
                                        disabled={!user}
                                    />
                                    <PasswordInput
                                        label="New password"
                                        value={newPassword}
                                        onChange={(e) => setNewPassword(e.target.value)}
                                        disabled={!user}
                                    />
                                    <PasswordInput
                                        label="Confirm new password"
                                        value={newPasswordConfirmation}
                                        onChange={(e) => setNewPasswordConfirmation(e.target.value)}
                                        disabled={!user}
                                    />
                                    <Button
                                        type="submit"
                                        fullWidth
                                        radius="md"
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
                    </Paper>
                </SimpleGrid>
            </Stack>
        </Container>
    )
}

export default Profile
