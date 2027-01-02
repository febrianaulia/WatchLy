// Runs inside VidFast's own page. VidFast shows its buttons as a finger lands, then its own tap handler hides them again
// about 0.3 s later. When a tap on hidden buttons leaves them hidden, a pointer movement brings them back.
(() => {
  if (location.hostname !== 'vidfast.vc' || window.watchlyKeepsControls) return;
  window.watchlyKeepsControls = true;
  const isHidden = () => {
    const row = document.querySelector('.vf-control-top');
    return row && getComputedStyle(row).opacity < 0.5;
  };
  addEventListener('pointerdown', ({ isTrusted, pointerType, target }) => {
    if (!isTrusted || pointerType !== 'touch' || target.tagName !== 'VIDEO' || !isHidden()) return;
    setTimeout(() => { if (isHidden()) target.dispatchEvent(new MouseEvent('mousemove', { bubbles: true, clientX: 100, clientY: 100 })); }, 700);
  }, true);
})();
