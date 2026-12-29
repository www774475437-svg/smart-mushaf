const s = (d, x = '') => `<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"${x}>${d}</svg>`;
export const I = {
  menu: s('<path d="M4 7h16M4 12h16M4 17h16"/>'), search: s('<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>'), moon: s('<path d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z"/>'),
  ask: s('<path d="M20 11.5a7.5 7.5 0 0 1-11 6.6L4 19.5l1.5-4.4A7.5 7.5 0 1 1 20 11.5z"/><path d="M14.6 9.2a2.3 2.3 0 1 0-3.5 2c.7.5 1 .9 1 1.7M12.1 15.2v.1"/>'),
  share: s('<path d="M12 15V4M8 7.5L12 4l4 3.5M6 11H5v9h14v-9h-1"/>'), copy: s('<rect x="8.5" y="8.5" width="11" height="11.5" rx="2.5"/><path d="M15.5 8.5V6A2 2 0 0 0 13.500 4H6.500A2 2 0 0 0 4.500 6v7.500a2 2 0 0 0 2 2h2"/>'),
  save: s('<path d="M7 4h10a1 1 0 0 1 1 1v15l-6-4-6 4V5a1 1 0 0 1 1-1z"/>'), print: s('<path d="M7 9V4h10v5M7 17H5a1 1 0 0 1-1-1v-6a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v6a1 1 0 0 1-1 1h-2"/><path d="M7 14h10v6H7z"/>'),
  next: s('<path d="M14.500 6l-6 6 6 6"/>', ' class="chev"'), sound: s('<path d="M4 10v4h3.500L12 18V6L7.500 10zM15.500 9.500a3.500 3.500 0 0 1 0 5M18 7a7 7 0 0 1 0 10"/>'),
};
