import React, { useState } from 'react';
import { Stage, Layer, Rect, Line, Text } from 'react-konva';

const ARTBOARD_W = 360;
const ARTBOARD_H = 640;

export const Canvas: React.FC = () => {
  const [scale, setScale] = useState(1);
  const [pos, setPos] = useState({ x: 100, y: 50 });

  const handleWheel = (e: any) => {
    e.evt.preventDefault();
    const delta = e.evt.deltaY > 0 ? 0.9 : 1.1;
    setScale((s) => Math.min(Math.max(s * delta, 0.25), 5));
  };

  // Grid lines (every 10px in artboard space)
  const gridLines: React.ReactNode[] = [];
  for (let i = 0; i <= ARTBOARD_W; i += 10) {
    gridLines.push(<Line key={`v${i}`} points={[i, 0, i, ARTBOARD_H]} stroke={i % 40 === 0 ? '#bbb' : '#eee'} strokeWidth={1} />);
  }
  for (let i = 0; i <= ARTBOARD_H; i += 10) {
    gridLines.push(<Line key={`h${i}`} points={[0, i, ARTBOARD_W, i]} stroke={i % 40 === 0 ? '#bbb' : '#eee'} strokeWidth={1} />);
  }

  return (
    <Stage
      width={900}
      height={700}
      scaleX={scale}
      scaleY={scale}
      x={pos.x}
      y={pos.y}
      draggable
      onWheel={handleWheel}
      onDragEnd={(e) => setPos({ x: e.target.x(), y: e.target.y() })}
      style={{ border: '1px solid #555', background: '#1e1e1e', cursor: 'grab' }}
    >
      <Layer>
        {/* Artboard background */}
        <Rect x={0} y={0} width={ARTBOARD_W} height={ARTBOARD_H} fill="#ffffff" stroke="#90a4ae" strokeWidth={2} />
        {/* Grid */}
        {gridLines}
        {/* Rulers labels */}
        <Text x={4} y={4} text={`${ARTBOARD_W}×${ARTBOARD_H}`} fontSize={10} fill="#999" />
        {/* Sample node */}
        <Rect x={40} y={40} width={280} height={60} fill="#e0e0e0" stroke="#90a4ae" cornerRadius={4} />
        <Text x={50} y={65} text="Display (ejemplo)" fontSize={12} fill="#333" />
      </Layer>
    </Stage>
  );
};