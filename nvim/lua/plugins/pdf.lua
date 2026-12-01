-- Multi-page PDF viewing.
--
-- snacks.image already renders PDFs (`pdf` is in its `formats`, and gs+magick
-- do the conversion), but only ever page 1: `Snacks.image.buf.attach` passes
-- the plain filename down, and the page is selectable only through the
-- `#page=N` suffix that `snacks.image.convert.get_page` strips off the src.
--
-- That suffix can't be fed back through `buf.attach` -- it gates on
-- `supports_file`, which reads the extension of "foo.pdf#page=2" as
-- "pdf#page=2" and renders the unsupported-format placeholder instead. So we
-- drive `placement` directly, which does no format gating. Everything
-- downstream (convert, cache, redraw) is snacks' own.

local function page_count(buf)
  local n = vim.b[buf].pdf_pages
  if not n then
    local ok, out = pcall(function() return vim.system({ "pdfinfo", vim.api.nvim_buf_get_name(buf) }):wait() end)
    n = ok and tonumber((out.stdout or ""):match "Pages:%s*(%d+)") or 1
    vim.b[buf].pdf_pages = n
  end
  return n
end

local function show(buf, page)
  local total = page_count(buf)
  page = math.min(math.max(page, 1), total)
  vim.b[buf].pdf_page = page
  Snacks.image.placement.clean(buf)
  Snacks.image.placement.new(buf, vim.api.nvim_buf_get_name(buf) .. "#page=" .. page, {
    conceal = true,
    auto_resize = true,
  })
  vim.api.nvim_echo({ { ("page %d/%d"):format(page, total), "Comment" } }, false, {})
end

---@type LazySpec
return {
  "AstroNvim/astrocore",
  ---@type AstroCoreOpts
  opts = {
    autocmds = {
      pdf_pages = {
        {
          -- snacks sets filetype=image on any image/pdf buffer it attaches to
          event = "FileType",
          pattern = "image",
          desc = "Page navigation for PDF buffers",
          callback = function(args)
            if not vim.api.nvim_buf_get_name(args.buf):lower():match "%.pdf$" then return end
            local map = function(lhs, rhs, desc) vim.keymap.set("n", lhs, rhs, { buffer = args.buf, desc = desc }) end
            map("]p", function() show(args.buf, (vim.b[args.buf].pdf_page or 1) + vim.v.count1) end, "PDF: next page")
            map("[p", function() show(args.buf, (vim.b[args.buf].pdf_page or 1) - vim.v.count1) end, "PDF: previous page")
            -- count-prefixed jump: `12gp`; bare `gp` goes to page 1
            map("gp", function() show(args.buf, vim.v.count1) end, "PDF: go to page (count)")
            map("G", function() show(args.buf, page_count(args.buf)) end, "PDF: last page")
          end,
        },
      },
    },
  },
}
