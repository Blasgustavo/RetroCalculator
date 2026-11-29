import React, { useState } from 'react';
import { Canvas } from './Canvas';
import './App.css';

export const App: React.FC = () => {
  const [selected, setSelected] = useState<string | null>(null);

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
        <aside className="panel">
          <div className="panel-header">Paleta de componentes</div>
          <div className="panel-content">
            <div className="component" draggable onDragStart={() => setSelected('display')}>Display</div>
            <div className="component" draggable onDragStart={() => setSelected('keyboard')}>Teclado</div>
            <div className="component" draggable onDragStart={() => setSelected('key')}>Tecla</div>
            <div className="component" draggable onDragStart={() => setSelected('image')}>Imagen</div>
            <div className="component" draggable onDragStart={() => setSelected('panel')}>Panel</div>
          </div>
        </aside>
        <main className="canvas-area">
          <Canvas />
        </main>
        <aside className="panel right">
          <div className="panel-header">Inspector</div>
          <div className="panel-content">
            {selected ? (
              <>
                <div className="inspector-field">
                  <label>Tipo</label>
                  <input value={selected} readOnly />
                </div>
                <div className="inspector-field">
                  <label>Key</label>
                  <input placeholder="calc.display" />
                </div>
                <div className="inspector-field">
                  <label>Color de fondo</label>
                  <input placeholder="#1E1B12" />
                </div>
              </>
            ) : (
              <p style={{ color: '#888', fontSize: 13 }}>Selecciona un nodo en el canvas</p>
            )}
          </div>
        </aside>
      </div>
    </div>
  );
};

export default App;