import React from 'react';
import { Stage, Layer, Rect, Text } from 'react-konva';

export const Canvas: React.FC = () => {
  return (
    <Stage width={800} height={600} style={{ border: '1px solid #ccc' }}>
      <Layer>
        <Rect x={50} y={50} width={200} height={100} fill="#e0e0e0" stroke="#90a4ae" />
        <Text x={60} y={90} text="Canvas listo" fontSize={14} />
      </Layer>
    </Stage>
  );
};