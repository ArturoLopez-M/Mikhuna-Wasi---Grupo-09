// Logotipo oficial de Mikhuna Wasi (gallo + inspiración andina).
// No modificar los trazos, colores ni proporciones del SVG: es la marca
// aprobada del proyecto.
export function MikhunaWasiLogo({ variant = "full" }: { variant?: "full" | "icon" }) {
  const RoosterEmblem = ({ className = "w-24 h-24" }: { className?: string }) => (
    <svg viewBox="0 0 180 155" className={className} fill="none" xmlns="http://www.w3.org/2000/svg">
      {/* Hojas orgánicas inferiores verde huacatay / salvia (#4B6B50) */}
      <path
        d="M78 122C63 123 48 120 39 111C32 104 33 93 41 88C39 95 43 101 50 101C47 96 49 90 55 88C54 94 59 99 67 101C75 103 82 109 84 117L78 122Z"
        fill="#4B6B50"
      />
      <path
        d="M102 122C117 123 132 120 141 111C148 104 147 93 139 88C141 95 137 101 130 101C133 96 131 90 125 88C126 94 121 99 113 101C105 103 98 109 96 117L102 122Z"
        fill="#4B6B50"
      />
      {/* Espiral triskel andina central */}
      <g stroke="#4B6B50" strokeWidth="2.4" strokeLinecap="round" fill="none">
        <path d="M90 124C90 120 94 118 96 121C98 124 94 128 90 126" />
        <path d="M90 124C86 122 83 125 85 128C87 131 92 129 91 125" />
        <path d="M90 124C93 127 92 132 88 132C84 132 84 127 88 125" />
      </g>

      {/* Patas del gallo */}
      <path
        d="M84 96L80 113M80 113L73 116M80 113L83 118M80 113L87 115"
        stroke="#181516"
        strokeWidth="2.6"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M93 96L91 114M91 114L85 118M91 114L94 119M91 114L99 116"
        stroke="#181516"
        strokeWidth="2.6"
        strokeLinecap="round"
        strokeLinejoin="round"
      />

      {/* Plumas de la cola arqueadas */}
      <path
        d="M68 84C52 80 43 62 46 41C47 34 50 30 53 31C51 43 54 55 62 63C56 51 56 37 61 28C63 25 66 26 66 30C64 42 66 53 72 61C69 49 70 38 74 32C76 30 78 32 78 36C77 47 79 57 83 63"
        fill="#181516"
      />

      {/* Cuerpo principal del gallo */}
      <path
        d="M66 75C66 61 77 52 90 50C95 43 97 34 99 26C101 20 107 18 112 21C115 23 116 27 114 31C117 33 117 37 113 39C115 41 114 45 110 46C111 54 112 64 109 74C105 87 95 97 82 97C72 97 66 87 66 75Z"
        fill="#181516"
      />

      {/* Cuello y lomo en tono ciruela/borgoña andino (#4A3B52) */}
      <path d="M92 49C96 41 98 33 100 26C104 26 108 29 109 35C110 42 109 49 105 55C100 54 95 52 92 49Z" fill="#4A3B52" />
      <path d="M73 61C79 56 87 54 94 55C90 59 83 62 75 63L73 61Z" fill="#4A3B52" />

      {/* Acento facial rojo rocoto (#C84B31) */}
      <path d="M101 23C104 21 108 22 109 26C107 28 103 28 101 26V23Z" fill="#C84B31" />
      {/* Ojo y pico */}
      <circle cx="106" cy="24.5" r="1.3" fill="#FAF8F5" />
      <path d="M112 22L119 24.5L112 27V22Z" fill="#181516" />

      {/* Cresta / Corona real */}
      <path d="M97 20L95 13L100 16L103 11L106 16L110 12L109 19L97 20Z" fill="#181516" />
      <path d="M97 19L109 18.5" stroke="#4A3B52" strokeWidth="1.5" />

      {/* Filetes blancos estilizados del ala */}
      <path
        d="M77 69C85 65 96 67 101 75C104 80 102 87 96 90"
        stroke="#FAF8F5"
        strokeWidth="2"
        strokeLinecap="round"
      />
      <path d="M73 79C79 83 87 84 93 81" stroke="#FAF8F5" strokeWidth="1.8" strokeLinecap="round" />
    </svg>
  );

  if (variant === "icon") {
    return (
      <div className="logo-icon">
        <RoosterEmblem className="w-9 h-9" />
      </div>
    );
  }

  return (
    <div className="logo-full">
      <RoosterEmblem className="w-32 h-28" />
      <h1>MIKHUNA WASI</h1>
      <p>DESDE 2026</p>
    </div>
  );
}
