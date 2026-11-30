import React, { useState } from 'react';
import { Canvas } from './Canvas';
import './App.css';

export const App: React.FC = () => {
  const [selected, setSelected] = useState<string | null>(null);
  const [tab, setTab] = useState<'props' | 'tokens' | 'formula'>('props');
  const [format, setFormat] = useState('mobile');

  return (
    <div className="studio">
      <header className="toolbar">
        <span className="logo">RetroDesign Studio</span>
        <div className="sep" />
        <button>Guardar</button>
        <button>Validar</button>
        <button>Compilar</button>
        <button>Publicar</button>
        <div style={{ flex: 1 }} />
        <button>Exportar</button>
      </header>
      <div className="body">
        <aside className="panel left">
          <div className="panel-header">
            <span>Paleta</span>
          </div>
          <div className="panel-content">
            <div className="format-selector">
              <button className={`format-btn ${format === 'mobile' ? 'active' : ''}`} onClick={() => setFormat('mobile')}>Mobile</button>
              <button className={`format-btn ${format === 'tablet' ? 'active' : ''}`} onClick={() => setFormat('tablet')}>Tablet</button>
              <button className={`format-btn ${format === 'desktop' ? 'active' : ''}`} onClick={() => setFormat('desktop')}>Desktop</button>
            </div>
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
          <div className="tabs">
            <div className={`tab ${tab === 'props' ? 'active' : ''}`} onClick={() => setTab('props')}>Props</div>
            <div className={`tab ${tab === 'tokens' ? 'active' : ''}`} onClick={() => setTab('tokens')}>Tokens</div>
            <div className={`tab ${tab === 'formula' ? 'active' : ''}`} onClick={() => setTab('formula')}>Fórmula</div>
          </div>
          <div className="panel-content">
            {tab === 'props' && (
              selected ? (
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
                    <label>Ancho</label>
                    <input type="number" placeholder="200" />
                  </div>
                  <div className="inspector-field">
                    <label>Alto</label>
                    <input type="number" placeholder="60" />
                  </div>
                </>
              ) : (
                <p style={{ color: '#888', fontSize: 13 }}>Selecciona un nodo en el canvas</p>
              )
            )}
            {tab === 'tokens' && (
              <>
                <div className="inspector-field">
                  <label>Color primario</label>
                  <input type="color" defaultValue="#FFB000" />
                </div>
                <div className="inspector-field">
                  <label>Color de fondo</label>
                  <input type="color" defaultValue="#1E1B12" />
                </div>
                <div className="inspector-field">
                  <label>Spacing</label>
                  <input type="number" defaultValue="8" />
                </div>
                <div className="inspector-field">
                  <label>Radius</label>
                  <input type="number" defaultValue="8" />
                </div>
              </>
            )}
            {tab === 'formula' && (
              <>
                <div className="inspector-field">
                  <label>Expresión</label>
                  <input placeholder="base*(1+tasa/100)" />
                </div>
                <button style={{ width: '100%', padding: '8px', background: '#007acc', color: '#fff', border: 'none', borderRadius: 4, cursor: 'pointer' }}>
                  Probar
                </button>
              </>
            )}
          </div>
        </aside>
      </div>
    </div>
  );
};

export default App;