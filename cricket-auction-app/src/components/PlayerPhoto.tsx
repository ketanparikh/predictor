import React, { useState } from 'react';
import { isDisplayablePhotoUrl } from '../utils/excelParser';

interface PlayerPhotoProps {
  src?: string | null;
  name: string;
  className?: string;
  imgClassName?: string;
}

export const PlayerPhoto: React.FC<PlayerPhotoProps> = ({
  src,
  name,
  className = '',
  imgClassName = 'w-full h-full object-cover',
}) => {
  const [failed, setFailed] = useState(false);
  const initials = String(name || '?').replace(/[^A-Za-z]/g, '').slice(0, 2).toUpperCase() || '?';
  const usable = isDisplayablePhotoUrl(src) && !failed;

  return (
    <div className={`overflow-hidden flex items-center justify-center ${className}`}>
      {usable ? (
        <img
          src={src || ''}
          alt={name}
          className={imgClassName}
          onError={() => setFailed(true)}
        />
      ) : (
        <span className="font-black tracking-tight">{initials}</span>
      )}
    </div>
  );
};
