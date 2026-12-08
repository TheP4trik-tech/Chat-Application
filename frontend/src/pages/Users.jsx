import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router'
import { Avatar, Box, Button, Container, Group, Paper, SimpleGrid, Stack, Text, TextInput, Title } from '@mantine/core'
import { IconMessageCircle2, IconSearch } from '@tabler/icons-react'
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

const MONTHS = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec']

function formatJoinedDate(dateString) {
    const date = new Date(dateString)
    return `${date.getDate()}. ${MONTHS[date.getMonth()]}. ${date.getFullYear()}`
}

function Users() {
    const [users, setUsers] = useState([])
    const [search, setSearch] = useState('')
    const [openingId, setOpeningId] = useState(null)
    const navigate = useNavigate()

    // Backend returns the existing chat if there already is one, otherwise creates it
    const openChat = async (recipientId) => {
        setOpeningId(recipientId)
        try {
            const response = await apiFetch('/api/v1/chats', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ recipient_id: recipientId }),
            })
            if (response.ok) {
                const data = await response.json()
                navigate(`/chat/${data.chat.id}`)
            }
        } finally {
            setOpeningId(null)
        }
    }

    useEffect(() => {
        apiFetch('/api/v1/users')
            .then(response => response.json())
            .then(data => setUsers(data.users))
    }, [])

    const filteredUsers = users.filter(user =>
        `${user.first_name} ${user.last_name}`.toLowerCase().includes(search.toLowerCase())
    )

    return (
        <Container size="lg" py={60}>
            <Stack gap="xl">
                <Title order={2}>Users</Title>

                <TextInput
                    placeholder="Search users..."
                    leftSection={<IconSearch size={16} />}
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    w={{ base: '100%', sm: 320 }}
                />

                <SimpleGrid cols={{ base: 1, sm: 2, md: 3 }} spacing="lg">
                    {filteredUsers.map(user => (
                        <Paper key={user.id} withBorder radius="lg" p="lg" style={{ overflow: 'hidden' }}>
                            {gradientBar()}
                            <Stack align="center" gap="xs">
                                <Avatar size={56} radius="xl" variant="gradient" gradient={{ from: 'teal', to: 'blue', deg: 45 }}>
                                    {`${user.first_name?.[0] ?? ''}${user.last_name?.[0] ?? ''}`}
                                </Avatar>
                                <Text fw={600}>
                                    {user.first_name} {user.last_name}
                                </Text>
                                <Text c="dimmed" size="sm">
                                    Joined {formatJoinedDate(user.created_at)}
                                </Text>
                                <Button
                                    mt="sm"
                                    fullWidth
                                    radius="md"
                                    variant="light"
                                    color="blue"
                                    loading={openingId === user.id}
                                    onClick={() => openChat(user.id)}
                                    leftSection={<IconMessageCircle2 size={16} />}
                                >
                                    Chat
                                </Button>
                            </Stack>
                        </Paper>
                    ))}
                </SimpleGrid>

                {filteredUsers.length === 0 && (
                    <Group justify="center" py="xl">
                        <Text c="dimmed">No users found.</Text>
                    </Group>
                )}
            </Stack>
        </Container>
    )
}

export default Users
