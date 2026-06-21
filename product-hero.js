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
