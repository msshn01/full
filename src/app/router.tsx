import { createBrowserRouter } from 'react-router'
import { CitizenPlaceholder, PanelPlaceholder } from './Placeholders'

// "/"      → Emircan: vatandaş uygulaması kabuğu (src/app/)
// "/panel" → Temel: belediye/AFAD paneli (src/features/panel/) — hazır olunca buradaki importu değiştir
export const router = createBrowserRouter([
  { path: '/', element: <CitizenPlaceholder /> },
  { path: '/panel', element: <PanelPlaceholder /> },
])
