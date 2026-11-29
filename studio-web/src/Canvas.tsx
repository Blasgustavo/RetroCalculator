import React, { useState } from 'react';
import { Stage, Layer, Rect, Line, Text } from 'react-konva';

export const Canvas: React.FC = () => {
  const [scale, setScale] = useState(1);
  const [pos, setPos] = useState({ x: 0, y: 0 });

  const handleWheel = (e: any) => {
    e.evt.preventDefault();
    const newScale = e.evt.deltaY > 0 ? scale * 0.9 : scale * 1.1;
    setScale(Math.min(Math.max(newScale, 0.5), 3));
  };

  // Grid lines
  const gridLines: React.ReactNode[] = [];
  for (let i = 0; i < 800; i += 40) {
    gridLines.push(<Line key={`v${i}`} points={[i, 0, i, 600]} stroke="#e0e0e0" strokeWidth={1} />);
    gridLines.push(<Line key={`h${i}`} points={[0, i, 800, i]} stroke="#e0e0e0" strokeWidth={1} />);
  }

  return (
    <Stage
      width={800}
      height={600}
      scaleX={scale}
      scaleY={scale}
      x={pos.x}
      y={pos.y}
      draggable
      onWheel={handleWheel}
      onDragEnd={(e) => setPos({ x: e.target.x(), y: e.target.y() })}
      style={{ border: '1px solid #90a4ae', background: '#fff' }}
    >
      <Layer>
        {gridLines}
        <Rect x={50} y={50} width={200} height={100} fill="#e0e0e0" stroke="#90a4ae" cornerRadius={4} />
        <Text x={60} y={90} text="Canvas interactivo" fontSize={14} />
      </Layer>
    </Stage>
  );
};