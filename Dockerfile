FROM mwaeckerlin/build
ENV CONTAINERNAME="build/node.js"
USER root
RUN npm i -g nexe
USER ${BUILD_USER}
RUN echo 'console.log("hello")' | nexe --clean --python=$(which python3) --loglevel verbose
# as many make jobs as processors, at most one per 2GiB of available memory (Node.js BUILDING.md: 8GB for make -j4)
RUN JOBS=$(awk -v cpus="$(nproc)" '/^MemAvailable:/ { jobs = int($2 / 2097152) } END { if (jobs > cpus + 0) jobs = cpus + 0; if (jobs < 1) jobs = 1; print jobs }' /proc/meminfo) \
 && echo 'console.log("hello")' | nexe --build --make=-j${JOBS} --python=$(which python3) --loglevel verbose
RUN strip -s -R .comment -R .gnu.version --strip-unneeded ~/.nexe/*/out/Release/node
RUN upx --lzma ~/.nexe/*/out/Release/node
RUN rm app
