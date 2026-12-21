if (level == undefined) exit;
if (level.project.freed) exit;
if (first) ldtk_draw_background(level, x, y);
if (which.shown) ldtk_draw_layer(level, which, x, y);
