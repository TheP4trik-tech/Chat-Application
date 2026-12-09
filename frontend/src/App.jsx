import { useEffect } from 'react'
import { AnimatePresence, motion, useReducedMotion } from 'framer-motion'
import { getCable } from './action_cable/cable.js'
import AuthPage from './pages/AuthPage.jsx'
import About from './pages/About.jsx'
import Settings from './pages/Settings.jsx'
import Users from './pages/Users.jsx'
import Chats from './pages/Chats.jsx'
import Profile from './pages/Profile.jsx'
import Chat from './pages/Chat.jsx'
import Room from './pages/Room.jsx'
import {Navigate, Route, Routes, useLocation} from "react-router";
import ProtectedRoute from "./components/ProtectedRoute.jsx";

function PageTransition({ children }) {
    const prefersReducedMotion = useReducedMotion()

    return (
        <motion.div
            initial={prefersReducedMotion ? { opacity: 0 } : { opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            exit={prefersReducedMotion ? { opacity: 0 } : { opacity: 0, y: -16 }}
            transition={{ duration: 0.25, ease: 'easeInOut' }}
        >
            {children}
        </motion.div>
    )
}

const PUBLIC_PATHS = ['/auth', '/about']

function App() {
    const location = useLocation()

    useEffect(() => {
        getCable()
    }, [])

    // Public pages animate in/out as whole pages (key = their path).
    // All logged-in pages share one key, so the layout (navbar) stays mounted
    // and only the page inside it changes.
    const routesKey = PUBLIC_PATHS.includes(location.pathname) ? location.pathname : 'app'

    return(
    <AnimatePresence mode="wait">
        <Routes location={location} key={routesKey}>
            <Route element={<ProtectedRoute />}>
                <Route path="/room" element={<Room />} />
                <Route path="/room/:id" element={<Room />} />
                <Route path="/chats" element={<Chats />} />
                <Route path="/chat/:id" element={<Chat />} />
                <Route path="/users" element={<Users />} />
                <Route path="/profile" element={<Profile />} />
                <Route path="/settings" element={<Settings />} />
            </Route>
            <Route path="/auth" element={<PageTransition><AuthPage /></PageTransition>} />
            <Route path="/about" element={<PageTransition><About /></PageTransition>} />
            {/* Opening the app: logged-in users land in the main room, everyone else on the landing page */}
            <Route index element={<Navigate to={localStorage.getItem('token') ? '/room' : '/about'} replace />} />
        </Routes>
    </AnimatePresence>
    )
}

export default App
