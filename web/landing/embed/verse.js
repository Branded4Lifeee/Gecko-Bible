/* Branded 4 Life: the verse of the day for any website.
   Paste where the box should go:
   <script src="https://branded4life.net/embed/verse.js" data-look="fire" async></script>
   data-look: fire (default), light, sepia or dark. data-header="off" hides the title line.
   data-align="center" centres the words. data-width sets the widest it gets (default 560px). */
(function () {
  var script = document.currentScript;
  if (!script) return;
  var origin = new URL(script.src).origin;
  var d = script.dataset;
  var query = '?look=' + encodeURIComponent(d.look || 'fire');
  if (d.header === 'off') query += '&header=off';
  if (d.align === 'center') query += '&align=center';
  var frame = document.createElement('iframe');
  frame.src = origin + '/embed/verse' + query;
  frame.title = 'Verse of the day';
  frame.loading = 'lazy';
  frame.setAttribute('scrolling', 'no');
  frame.style.cssText =
    'display:block;width:100%;max-width:' + (d.width || '560px') + ';height:240px;border:0;margin:' +
    (d.align === 'center' ? '0 auto' : '0') + ';background:transparent;color-scheme:normal';
  script.parentNode.insertBefore(frame, script.nextSibling);
  window.addEventListener('message', function (e) {
    if (e.source === frame.contentWindow && e.origin === origin && e.data && e.data.b4lVerseHeight) {
      frame.style.height = e.data.b4lVerseHeight + 'px';
    }
  });
})();
