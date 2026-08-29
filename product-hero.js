document.querySelectorAll('.hero[data-bg]').forEach(function (hero) {
    var url = hero.getAttribute('data-bg');
    var fallback = hero.getAttribute('data-bg-fallback');
    hero.style.backgroundImage = 'url("' + url + '")';
    if (fallback) {
        var img = new Image();
        img.onerror = function () { hero.style.backgroundImage = 'url("' + fallback + '")'; };
        img.src = url;
    }
});

(function () {
    if (document.querySelector('.site-brand-bar')) return;

    var bar = document.createElement('header');
    bar.className = 'site-brand-bar';
    bar.innerHTML =
        '<a href="index.html" class="site-brand-link" aria-label="Codeestack home">' +
        '<img src="Images/logo2-nobg.png" alt="Codeestack" class="site-brand-logo" width="512" height="512" loading="eager" decoding="async">' +
        '</a>' +
        '<a href="index.html" class="site-brand-home">Home</a>';

    document.body.classList.add('has-site-brand-bar');
    document.body.insertBefore(bar, document.body.firstChild);
})();
