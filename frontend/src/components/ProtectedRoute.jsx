import { Navigate, Outlet } from 'react-router'
import Navbar from './Navbar.jsx'
import InboxNotifier from './InboxNotifier.jsx'
import { AppBackdrop } from './AppPage.jsx'
import { heroGradient } from '../theme.js'

// Used as a layout route in App.jsx: the navbar stays mounted while the pages
// inside <Outlet /> change, so its active pill can slide between tabs.
function ProtectedRoute() {
    // check if the user is logged in, if not, redirect to the login page
    // JWT is stored in local storage, User can "fake" it, but he will get rejected by the server
    const token = localStorage.getItem('token')
    if (token === null) {
        return <Navigate to="/auth" replace />
    }

    // Every logged-in page shares the same background as the About page
    return (
        <div style={{ minHeight: '100svh', background: heroGradient, position: 'relative' }}>
            <AppBackdrop />
            <InboxNotifier />
            <Navbar />
            <div style={{ position: 'relative', zIndex: 1 }}>
                <Outlet />
            </div>
        </div>
    )
}

export default ProtectedRoute
