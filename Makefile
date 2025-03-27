#######################################################################
# 
# Just used for cleaning
# 
#######################################################################

clean:
	rm -rf cleanup.*.output remove_stns.*.output

distclean: clean
	rm -rf *output results_cpals results_cpapr
