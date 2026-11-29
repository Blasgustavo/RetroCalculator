import React from 'react';
import { Canvas } from './Canvas';

export const App: React.FC = () => {
  return (
    <div style={{ display: 'flex', height: '100vh' }}>
      <aside style={{ width: 240, borderRight: '1px solid #ccc', padding: 16 }}>
        <h3>Paleta</h3>
        <p>Componentes (próximamente)</p>
      </aside>
      <main style={{ flex: 1, display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
        <Canvas />
      </main>
      <aside style={{ width: 280, borderLeft: '1px solid #ccc', padding: 16 }}>
        <h3>Inspector</h3>
        <p>Propiedades (próximamente)</p>
      </aside>
    </div>
  );
};

export default App;