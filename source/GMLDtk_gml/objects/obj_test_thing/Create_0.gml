// For the self-test of ldtk_spawn.
in_create = variable_instance_exists(id, "whole") ? whole : undefined;
called = 0;
on_ldtk_ready = function() { called++; };
