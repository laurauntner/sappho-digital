(function () {
    var latestQueryString = null;

    function getSparnatural() {
        return document.getElementById("sparnatural");
    }

    function applyToEditor(rawQueryString) {
        var sparnatural = getSparnatural();
        var editor = document.getElementById("queryEditor");
        if (!sparnatural || !editor || !rawQueryString) return;

        var expanded;
        try {
            expanded = sparnatural.expandSparql(rawQueryString);
        } catch (e) {
            expanded = rawQueryString;
        }

        editor.value = expanded;

        document.querySelectorAll(".examples .example-btn").forEach(function (btn) {
            btn.style.removeProperty("background-color");
            btn.style.removeProperty("color");
            btn.style.removeProperty("border-color");
            btn.classList.remove("active");
        });

        editor.scrollIntoView({ behavior: "smooth", block: "center" });
        editor.focus();
    }

    document.addEventListener("DOMContentLoaded", function () {
        var sparnatural = getSparnatural();
        if (!sparnatural) return;

        sparnatural.addEventListener("queryUpdated", function (event) {
            latestQueryString = event.detail && event.detail.queryString;
        });

        sparnatural.addEventListener("submit", function () {
            applyToEditor(latestQueryString);
        });

        sparnatural.addEventListener("reset", function () {
            latestQueryString = null;
        });

        document.addEventListener(
            "click",
            function (event) {
                var path = event.composedPath ? event.composedPath() : [event.target];
                var inStartClassGroup = path.some(function (el) {
                    return el.classList && el.classList.contains("StartClassGroup");
                });
                if (inStartClassGroup) {
                    document.body.classList.add("sparnatural-start-opened");
                }
            },
            true
        );

        var page = document.getElementById("page");
        var sparnaturalRoot = document.querySelector("#sparnaturalSection .Sparnatural");
        if (page && sparnaturalRoot) {
            var redrawScheduled = false;
            page.addEventListener("scroll", function () {
                if (redrawScheduled) return;
                redrawScheduled = true;
                requestAnimationFrame(function () {
                    redrawScheduled = false;
                    sparnaturalRoot.dispatchEvent(
                        new CustomEvent("redrawBackgroundAndLinks", { bubbles: true })
                    );
                });
            });
        }
    });
})();
