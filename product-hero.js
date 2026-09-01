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
    if (document.getElementById('siteNav') || document.querySelector('footer .footer-grid')) {
        return;
    }

    function ensureStylesheet(href, id) {
        if (document.getElementById(id) || document.querySelector('link[href="' + href + '"]')) return;
        var link = document.createElement('link');
        link.id = id;
        link.rel = 'stylesheet';
        link.href = href;
        document.head.appendChild(link);
    }

    ensureStylesheet(
        'https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.0/css/all.min.css',
        'fa-chrome'
    );
    ensureStylesheet(
        'https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Poppins:wght@400;500;600;700&display=swap',
        'fonts-chrome'
    );

    var page = (location.pathname.split('/').pop() || 'index.html').toLowerCase();
    var home = 'index.html';
    var active = {
        'career.html': 'careers'
    }[page] || '';

    function navClass(key) {
        return active === key ? 'nav-link active' : 'nav-link';
    }

    var nav = document.createElement('nav');
    nav.id = 'siteNav';
    nav.className = 'site-chrome-nav';
    nav.innerHTML =
        '<div class="nav-inner">' +
        '<a href="' + home + '#home" class="logo" aria-label="Codeestack home">' +
        '<span class="logo-mark">' +
        '<img src="Images/logo2-header.png" alt="Codeestack — SECURE. SCALABLE. SUPERIOR." class="logo-img" width="434" height="246" loading="eager" decoding="async">' +
        '</span></a>' +
        '<button class="nav-toggle" id="siteNavToggle" aria-label="Toggle navigation"><i class="fas fa-bars"></i></button>' +
        '<div class="nav-links" id="siteNavLinks">' +
        '<a href="' + home + '#home" class="' + navClass('home') + '">Home</a>' +
        '<a href="' + home + '#products" class="' + navClass('products') + '">Products</a>' +
        '<a href="' + home + '#services" class="' + navClass('services') + '">Services</a>' +
        '<a href="' + home + '#integration" class="' + navClass('integration') + '">Integration</a>' +
        '<a href="' + home + '#clients" class="' + navClass('clients') + '">Our Clients</a>' +
        '<a href="' + home + '#about" class="' + navClass('about') + '">About</a>' +
        '<a href="Career.html" class="' + navClass('careers') + '">Careers</a>' +
        '<a href="' + home + '#contact" class="nav-link nav-cta">Contact Us</a>' +
        '</div></div>';

    var footer = document.createElement('footer');
    footer.id = 'siteFooter';
    footer.className = 'site-chrome-footer';
    footer.innerHTML =
        '<div class="footer-grid">' +
        '<div>' +
        '<div class="footer-brand-wrap">' +
        '<img src="Images/logo2-nobg.png" alt="Codeestack — SECURE. SCALABLE. SUPERIOR." class="footer-logo" width="512" height="230" loading="lazy" decoding="async">' +
        '</div>' +
        '<p class="footer-desc">Business software and integration solutions — ERP, POS, WMS, and factory automation built in India, for the world.</p>' +
        '<div class="social-links">' +
        '<a href="https://www.linkedin.com/company/codeestack" target="_blank" rel="noopener noreferrer" aria-label="LinkedIn"><i class="fab fa-linkedin-in"></i></a>' +
        '<a href="https://www.facebook.com/codeestack" target="_blank" rel="noopener noreferrer" aria-label="Facebook"><i class="fab fa-facebook-f"></i></a>' +
        '<a href="https://www.instagram.com/codeestack" target="_blank" rel="noopener noreferrer" aria-label="Instagram"><i class="fab fa-instagram"></i></a>' +
        '<a href="https://www.youtube.com/@codeestack" target="_blank" rel="noopener noreferrer" aria-label="YouTube"><i class="fab fa-youtube"></i></a>' +
        '<a href="https://wa.me/919923262489?text=Hello%20Codeestack" target="_blank" rel="noopener noreferrer" aria-label="WhatsApp"><i class="fab fa-whatsapp"></i></a>' +
        '</div></div>' +
        '<div class="footer-col">' +
        '<h4>Products</h4>' +
        '<a href="ERP.html">ERP Software</a>' +
        '<a href="POS.html">POS Software</a>' +
        '<a href="Accounting.html">Accounting</a>' +
        '<a href="StackWMS.html">Stack WMS</a>' +
        '<a href="TMS.html">TMS Pro</a>' +
        '<a href="Manufacturing.html">Production Mgmt</a>' +
        '</div>' +
        '<div class="footer-col">' +
        '<h4>Company</h4>' +
        '<a href="FactoryAutomation.html">Factory Automation</a>' +
        '<a href="Career.html">Careers</a>' +
        '<a href="' + home + '#about">About Us</a>' +
        '<a href="' + home + '#contact">Contact</a>' +
        '<a href="mailto:info@codeestack.com">info@codeestack.com</a>' +
        '</div></div>' +
        '<div class="footer-bottom">&copy; 2026 Codeestack. All Rights Reserved.</div>';

    document.body.classList.add('has-site-chrome');
    document.body.insertBefore(nav, document.body.firstChild);
    document.body.appendChild(footer);

    var toggle = document.getElementById('siteNavToggle');
    var links = document.getElementById('siteNavLinks');
    toggle?.addEventListener('click', function () {
        links.classList.toggle('open');
    });
    links?.querySelectorAll('a').forEach(function (link) {
        link.addEventListener('click', function () {
            links.classList.remove('open');
        });
    });

    window.addEventListener('scroll', function () {
        nav.classList.toggle('scrolled', window.scrollY > 40);
    });
})();
