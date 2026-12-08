LOCAL ?= $(HOME)/.local
BINDIR ?= $(LOCAL)/bin

.PHONY: install uninstall

install:
	@mkdir -p "$(BINDIR)"
	@chmod 755 todo.sh
	@if [ -L "$(BINDIR)/todo" ]; then \
		echo "todo is already installed"; \
	elif [ -e "$(BINDIR)/todo" ]; then \
		echo "Error: another file named todo already exist."; \
		exit 1;  \
	else \
		ln -s "$(CURDIR)/todo.sh" "$(BINDIR)/todo" && \
		echo "todo installed successfully"; \
	fi

uninstall:
	@rm -f "$(BINDIR)/todo" && \
	echo "todo uninstalled successfully"