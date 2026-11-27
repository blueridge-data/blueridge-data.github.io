// Builds the "On this page" list from the h2 headings of a project page.
// Works the same for Markdown and Org pages, and gives headings anchors.
(function () {
  var list = document.getElementById("toc-list");
  if (!list) return;

  var headings = document.querySelectorAll(".prose h2");
  if (headings.length < 2) {
    list.closest(".toc").remove();
    return;
  }

  headings.forEach(function (h) {
    if (!h.id) {
      h.id = h.textContent.toLowerCase().trim()
        .replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    }
    var a = document.createElement("a");
    a.href = "#" + h.id;
    a.textContent = h.textContent;
    var li = document.createElement("li");
    li.appendChild(a);
    list.appendChild(li);
  });
})();
