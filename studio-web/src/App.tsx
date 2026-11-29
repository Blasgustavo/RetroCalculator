import React, { useState } from 'react';
import { Canvas } from './Canvas';
import './App.css';

export const App: React.FC = () => {
  const [selected] = useState<string | null>(null);

  return (
    <div className="studio">
      <header className="toolbar">
        <span className="title">RetroDesign Studio</span>
        <button>Guardar</button>
        <button>Validar</button>
        <button>Compilar</button>
        <button>Publicar</button>
      </header>
      <div className="body">
        <aside className="palette">
          <h3>Paleta</h3>
          <div className="component" draggable>Display</div>
          <div className="component" draggable>Teclado</div>
          <div className="component" draggable>Tecla</div>
          <div className="component" draggable>Imagen</div>
        </aside>
        <main className="canvas-area">
          <Canvas />
        </main>
        <aside className="inspector">
          <h3>Inspector</h3>
          {selected ? <p>Seleccionado: {selected}</p> : <p>Selecciona un nodo</p>}
        </aside>
      </div>
    </div>
  );
};

export default App;