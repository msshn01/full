// Geçici sayfalar. Gerçek ekranlar hazır olunca router.tsx'teki importlar değiştirilecek.

export function CitizenPlaceholder() {
  return (
    <div className="pt-safe px-safe">
      <main className="p-6">
        <h1 className="text-2xl font-bold">ŞehirAsistan Erzincan</h1>
        <p className="mt-2">Vatandaş uygulaması burada olacak.</p>
      </main>
    </div>
  )
}

export function PanelPlaceholder() {
  return (
    <main className="p-6">
      <h1 className="text-2xl font-bold">Belediye / AFAD Paneli</h1>
      <p className="mt-2">Panel burada olacak.</p>
    </main>
  )
}
