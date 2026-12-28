// Home page hero: rotating headline, panel views, snap keys, pointer tilt and scroll reveal.
(function () {
  var hero = document.querySelector('.hero.home');
  if (!hero) return;
  var still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var $ = function (s) { return Array.prototype.slice.call(document.querySelectorAll(s)); };

  var shots = $('.tilt .shot'), pills = $('.pills button'), current = 0, cycle;
  function show(i) {
    current = i;
    shots.forEach(function (s, n) { s.classList.toggle('on', n === i); });
    pills.forEach(function (p, n) { p.classList.toggle('on', n === i); p.setAttribute('aria-pressed', n === i); });
  }
  pills.forEach(function (p, n) { p.addEventListener('click', function () { clearInterval(cycle); show(n); }); });

  var snap = document.getElementById('snap'), toast = document.getElementById('toast'), back;
  var names = { left: 'Left half', right: 'Right half', full: 'Full screen' };
  function press(button) {
    var pos = button.dataset.snap;
    snap.dataset.pos = pos;
    toast.textContent = '⌃⌥⌘ ' + button.dataset.key + '  ' + names[pos];
    toast.classList.add('on');
    button.classList.add('down');
    setTimeout(function () { button.classList.remove('down'); }, 160);
    clearTimeout(back);
    back = setTimeout(function () { snap.dataset.pos = 'rest'; toast.classList.remove('on'); }, 1600);
  }
  var keys = $('.keys button');
  keys.forEach(function (b) { b.addEventListener('click', function () { press(b); }); });
  // The plain number keys work too, while the hero is on screen.
  document.addEventListener('keydown', function (e) {
    if (e.metaKey || e.ctrlKey || e.altKey || window.scrollY > hero.offsetHeight / 2) return;
    keys.forEach(function (b) { if (b.dataset.key === e.key) press(b); });
  });

  if (still) return;
  cycle = setInterval(function () { show(1 - current); }, 5000);

  var words = ['exactly where you want it.', 'one shortcut away.', 'back after you unplug.', 'on the right screen.'];
  var swap = document.getElementById('swap'), w = 0;
  setInterval(function () {
    swap.classList.add('out');
    setTimeout(function () { swap.textContent = words[++w % words.length]; swap.classList.remove('out'); }, 300);
  }, 3200);

  var tilt = document.getElementById('tilt');
  hero.addEventListener('pointermove', function (e) {
    if (e.pointerType !== 'mouse') return;
    var r = hero.getBoundingClientRect(), x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
    hero.style.setProperty('--mx', x * 100 + '%');
    hero.style.setProperty('--my', y * 100 + '%');
    if (window.innerWidth > 860) {
      tilt.style.setProperty('--ry', (-12 + x * 12) + 'deg');
      tilt.style.setProperty('--rx', (9 - y * 8) + 'deg');
    }
  });

  if ('IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('seen'); io.unobserve(e.target); } });
    }, { threshold: 0.12 });
    $('.card, .split > *, .steps li, .dl-box').forEach(function (el) { el.classList.add('reveal'); io.observe(el); });
  }
})();
