" Rice wallpaper Vim theme loader, installed by the rice installer.
" The wallpaper generator refreshes ~/.config/rice/theme/vim.vim on every
" change; this plugin keeps the running editor in sync without requiring a
" custom .vimrc.
if exists('g:loaded_rice_wallpaper_theme')
  finish
endif
let g:loaded_rice_wallpaper_theme = 1

function! RiceWallpaperRefresh() abort
  let l:name = get(g:, 'colors_name', 'rice-complement')
  let l:file = l:name ==# 'rice-wallpaper' ? 'vim-wallpaper.vim' : 'vim.vim'
  let l:path = expand('~/.config/rice/theme/' . l:file)
  if !filereadable(l:path)
    return
  endif
  let l:stamp = get(readfile(l:path, '', 1), 0, '')
  if get(g:, 'rice_theme_stamp', '') !=# l:stamp
    execute 'source ' . fnameescape(l:path)
    let g:rice_theme_stamp = l:stamp
  endif
endfunction

call RiceWallpaperRefresh()

augroup RiceWallpaperPluginTheme
  autocmd!
  autocmd FocusGained,VimEnter * call RiceWallpaperRefresh()
augroup END
